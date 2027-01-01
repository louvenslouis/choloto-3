const {createHash} = require("node:crypto");
const {FieldPath} = require("firebase-admin/firestore");
const {orderedPage, pageCursor, pageSize, idPattern} = require("./community_paging");
const {HttpsError} = require("firebase-functions/v1/https");

const {lifetime, removedStory, statisticsRef} = require("./community_retention");
const {reportThreshold, suspensionMs} = require("./community_auto_suspension");
const requestIdPattern = /^[a-zA-Z0-9_-]{16,80}$/;

function invalid() {
  throw new HttpsError("invalid-argument", "Invalid community story request.");
}

function validateText(text, limit) {
  if (typeof text !== "string") invalid();
  const value = text.trim();
  if (!value || Array.from(value).length > limit) invalid();
  return value;
}

// Only a private account digest is stored. Public responses whitelist their fields.
// A digest scoped to the authenticated caller makes a retried request idempotent.
function privateKey(...parts) {
  return createHash("sha256").update(JSON.stringify(parts)).digest("hex");
}

function checkActive(data, now) {
  if (!data || data.removedAt || data.expiresAt <= now) {
    throw new HttpsError("not-found", "Community story unavailable.");
  }
}

function otherAuthor(key, memberKey) {
  // Stories from before author attribution have no suspension to look up.
  return key !== memberKey && typeof key === "string" && idPattern.test(key) ? key : null;
}

function publicPost(id, data, liked, memberKey) {
  const {text, createdAt, expiresAt, likeCount, commentCount} = data;
  return {id, text, createdAt, expiresAt, likeCount, commentCount, liked, ...(memberKey && data.ownerKey === memberKey ? {isMine: true} : {})};
}

function publicComment(id, data) {
  return {id, text: data.text, createdAt: data.createdAt};
}

const fields = new Map([
  ["list", ["cursor"]],
  ["get", ["id"]],
  ["publish", ["text", "requestId"]],
  ["edit", ["id", "text", "previousText"]],
  ["delete", ["id"]],
  ["like", ["id", "liked"]],
  ["comments", ["id", "cursor"]],
  ["comment", ["id", "text", "requestId"]],
  ["report", ["id"]],
]);

function createCommunityStories({firestore, clock = Date.now}) {
  const posts = firestore.collection("communityStories");
  const suspensions = firestore.collection("communitySuspensions");

  // Most authors have no ban and most readers have not liked every post.
  // A list only needs matches. An IN clause accepts at most 30 references.
  async function matchingDocuments(collection, refs, ...fields) {
    const found = [];
    for (let i = 0; i < refs.length; i += 30) {
      const ids = refs.slice(i, i + 30);
      try {
        const page = await collection.where(FieldPath.documentId(), "in", ids).select(...fields).get();
        found.push(...page.docs);
      } catch (error) {
        // Preserve the original point reads if an index is unavailable.
        if (error.code !== 9 && error.code !== "failed-precondition") throw error;
        found.push(...(await firestore.getAll(...ids)).filter(doc => doc.exists));
      }
    }
    return found;
  }

  async function readSuspensions(reader, keys, cache = new Map()) {
    const missing = new Set(keys.filter((key) => key && !cache.has(key)));
    if (missing.size) {
      const refs = Array.from(missing, (key) => suspensions.doc(key));
      // Transactions still need missing snapshots to create a ban atomically.
      const bans = reader === firestore ?
        await matchingDocuments(suspensions, refs, "until") :
        await reader.getAll(...refs, {fieldMask: ["until"]});
      for (const key of missing) cache.set(key, null);
      for (const ban of bans) cache.set(ban.id, ban);
    }
    return cache;
  }

  return async (data, context) => {
    const action = data?.action;
    const allowed = fields.get(action);
    if (!allowed || Object.keys(data).some((key) =>
      key !== "action" && key !== "guestKey" && !allowed.includes(key))) invalid();
    if (allowed.includes("id") && (typeof data.id !== "string" || !idPattern.test(data.id))) invalid();
    if (allowed.includes("requestId") &&
        (typeof data.requestId !== "string" || !requestIdPattern.test(data.requestId))) invalid();

    const uid = context.auth?.uid;
    // The released guest flow has no Firebase user. Its bearer secret stays on
    // that installation and is never returned or stored, even on private docs.
    const guestKey = data.guestKey;
    if (guestKey !== undefined && (typeof guestKey !== "string" || !/^[a-zA-Z0-9_-]{43}$/.test(guestKey) ||
        Buffer.from(guestKey, "base64url").toString("base64url") !== guestKey)) invalid();
    const provider = context.auth?.token?.firebase?.sign_in_provider;
    const isMember = Boolean(uid && provider && provider !== "anonymous");
    if (!isMember && ["publish", "comment", "edit", "delete"].includes(action)) {
      throw new HttpsError("unauthenticated", "Sign in to publish or comment.");
    }
    const memberKey = uid ? privateKey("auth", uid) : guestKey ? privateKey("guest", guestKey) : null;
    if (!memberKey && !["list", "get", "comments"].includes(action)) {
      throw new HttpsError("unauthenticated", "A community session is required.");
    }
    const likeRef = (ref) => ref.collection("reactions").doc(memberKey);

    if (action === "list") {
      const query = posts.where("createdAt", ">", clock() - lifetime);
      let next = orderedPage(query, data.cursor);
      const bans = new Map();
      const docs = [];
      // Fill the page and its lookahead with visible posts only. A hidden
      // author's ID must never appear in the cursor or in a like lookup.
      while (docs.length <= pageSize) {
        const page = await next.get();
        await readSuspensions(firestore, page.docs.map((doc) => otherAuthor(doc.get("ownerKey"), memberKey)), bans);
        const now = clock();
        for (const doc of page.docs) {
          if (doc.get("expiresAt") > now && !doc.get("removedAt") &&
              !(bans.get(doc.get("ownerKey"))?.get("until") > now)) docs.push(doc);
        }
        if (page.size <= pageSize) break;
        next = next.startAfter(page.docs[page.size - 1]);
      }
      const visible = docs.slice(0, pageSize);
      const refs = memberKey ? visible.map(doc => likeRef(doc.ref)) : [];
      const matches = refs.length ? await matchingDocuments(firestore.collectionGroup("reactions"), refs) : [];
      // The same reader has the same document ID on different posts.
      const likes = new Set(matches.map(doc => doc.ref.path));
      const serverTime = clock();
      const items = visible.map((doc, index) => publicPost(doc.id, doc.data(), likes.has(refs[index]?.path), memberKey))
        .filter((post) => post.expiresAt > serverTime);
      return {posts: items, nextCursor: pageCursor(docs), serverTime};
    }

    const id = action === "publish" ? privateKey("post", memberKey, data.requestId) : data.id;
    const ref = posts.doc(id);
    const text = allowed.includes("text") ? validateText(data.text, action === "comment" ? 300 : 500) : null;
    if (action === "like" && typeof data.liked !== "boolean") invalid();

    return firestore.runTransaction(async (tx) => {
      const writing = ["publish", "comment", "edit"].includes(action);
      const [snapshot, directBan] = writing ?
        await tx.getAll(ref, firestore.collection("communityBans").doc(uid)) : [await tx.get(ref)];
      const directUntil = directBan?.get("until")?.toMillis?.();
      if (directUntil > clock()) {
        throw new HttpsError("permission-denied", "Community posting and app comments suspended.", {
          suspendedUntil: directUntil,
          automaticSuspension: directBan.get("appliedBy") === "automatic",
        });
      }
      let post = snapshot.data();

      const author = otherAuthor(post?.ownerKey, memberKey);
      const bans = await readSuspensions(tx, [author, writing ? memberKey : null]);
      const until = bans.get(memberKey)?.get("until");
      if (until > clock()) {
        throw new HttpsError("permission-denied", "Community posting and app comments suspended.", {suspendedUntil: until});
      }
      const authorBan = bans.get(author);
      if (authorBan?.get("until") > clock()) {
        // A retry of the report that triggered the suspension still succeeds.
        if (action === "report" && (await tx.get(ref.collection("reports").doc(memberKey))).exists) {
          checkActive(post, clock());
          return {reported: true};
        }
        throw new HttpsError("not-found", "Community story unavailable.");
      }
      if (action === "delete" || action === "edit") {
        if (!post) throw new HttpsError("not-found", "Community story unavailable.");
        if (post.ownerKey !== memberKey) throw new HttpsError("permission-denied", "Owner required.");
        if (action === "delete") {
          // Keep the id reserved: retrying the original publish cannot revive it.
          if (!post.removedAt) tx.set(ref, removedStory(post, clock()));
          return {deleted: true};
        }
        checkActive(post, clock());
        if (post.text !== data.previousText && post.text !== text) {
          throw new HttpsError("aborted", "The status has already changed.");
        }
      }

      if (action === "publish" && !snapshot.exists) {
        if ((await tx.get(statisticsRef(ref))).exists) {
          throw new HttpsError("not-found", "Community story unavailable.");
        }
        const createdAt = clock();
        post = {text, ownerKey: memberKey, createdAt, expiresAt: createdAt + lifetime, likeCount: 0, commentCount: 0};
        tx.create(ref, post);
        return {post: publicPost(id, post, false, memberKey), serverTime: createdAt};
      }

      checkActive(post, clock());
      if (action === "comments") {
        const query = orderedPage(ref.collection("comments"), data.cursor);
        const {docs} = await tx.get(query);
        const serverTime = clock();
        checkActive(post, serverTime);
        return {
          comments: docs.slice(0, pageSize).map((doc) => publicComment(doc.id, doc.data())),
          nextCursor: pageCursor(docs),
          serverTime,
        };
      }

      if (action === "report") {
        const reportRef = ref.collection("reports").doc(memberKey);
        const report = await tx.get(reportRef);
        const createdAt = clock();
        checkActive(post, createdAt);
        if (report.exists) return {reported: true};
        const changes = {
          reportCount: (post.reportCount || 0) + 1,
          reportVersion: (post.reportVersion ?? post.reportCount ?? 0) + 1,
        };
        if (!post.autoSuspensionHandled) {
          // resolve resets reportCount. Start a fresh count even when the
          // first new report is a guest's. Historical reports stay manual.
          const pending = post.reportCount ? (post.memberReportCount ?? 0) : 0;
          changes.memberReportCount = pending + (isMember && author ? 1 : 0);
          if (author && changes.memberReportCount === reportThreshold) {
            // The same transaction already checked this author's suspension.
            changes.autoSuspensionHandled = true;
            if (!authorBan.exists || authorBan.get("until") <= createdAt) {
              tx.set(authorBan.ref, {startedAt: createdAt, until: createdAt + suspensionMs, appliedBy: "automatic"});
            }
          }
        }
        tx.create(reportRef, {createdAt});
        tx.update(ref, changes);
        return {reported: true};
      }

      const liked = memberKey ? (await tx.get(likeRef(ref))).exists : false;
      const serverTime = clock();
      checkActive(post, serverTime);
      if (action === "like" && liked !== data.liked) {
        if (data.liked) tx.create(likeRef(ref), {createdAt: serverTime});
        else tx.delete(likeRef(ref));
        post.likeCount += data.liked ? 1 : -1;
        tx.update(ref, {likeCount: post.likeCount});
      }
      if (action === "edit" && post.text !== text) {
        // Preserve the original publish retry contract after the author edits.
        tx.update(ref, {text, originalTextKey: post.originalTextKey || privateKey("text", id, post.text)});
        post.text = text;
      }
      const result = {post: publicPost(id, post, action === "like" ? data.liked : liked, memberKey), serverTime};
      if (action === "comment") {
        const commentId = privateKey("comment", memberKey, id, data.requestId);
        const commentRef = ref.collection("comments").doc(commentId);
        const existing = await tx.get(commentRef);
        const createdAt = clock();
        checkActive(post, createdAt);
        if (existing.get("removedAt")) throw new HttpsError("not-found", "Comment removed.");
        if (existing.exists && existing.get("text") !== text) invalid();
        if (!existing.exists) {
          tx.create(commentRef, {text, createdAt, ownerKey: memberKey});
          tx.update(ref, {commentCount: ++post.commentCount});
        }
        result.post.commentCount = post.commentCount;
        result.comment = publicComment(commentId, existing.data() || {text, createdAt});
        result.serverTime = createdAt;
      } else if (action === "publish" && (post.originalTextKey ? post.originalTextKey !== privateKey("text", id, text) : post.text !== text)) {
        invalid();
      }
      return result;
    });
  };
}

module.exports = {createCommunityStories};
