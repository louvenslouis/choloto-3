const {createHash} = require("node:crypto");
const {FieldPath} = require("firebase-admin/firestore");
const {HttpsError} = require("firebase-functions/v1/https");

const lifetime = 24 * 60 * 60 * 1000;
const pageSize = 30;
const idPattern = /^[a-f0-9]{64}$/;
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

// No profile data or author identifier goes into a post, comment, or public ID.
// A digest scoped to the authenticated caller makes a retried request idempotent.
function privateKey(...parts) {
  return createHash("sha256").update(JSON.stringify(parts)).digest("hex");
}

function checkActive(data, now) {
  if (!data || data.expiresAt <= now) {
    throw new HttpsError("not-found", "Community story unavailable.");
  }
}

function publicPost(id, data, liked) {
  const {text, createdAt, expiresAt, likeCount, commentCount} = data;
  return {id, text, createdAt, expiresAt, likeCount, commentCount, liked};
}

function publicComment(id, data) {
  return {id, text: data.text, createdAt: data.createdAt};
}

function orderedPage(query, cursor) {
  query = query.orderBy("createdAt", "desc").orderBy(FieldPath.documentId(), "desc");
  if (cursor != null) {
    if (typeof cursor !== "string" || cursor.length > 96) invalid();
    const parts = cursor.split(".");
    if (parts.length !== 2 || !/^\d{1,15}$/.test(parts[0]) || !idPattern.test(parts[1])) invalid();
    query = query.startAfter(Number(parts[0]), parts[1]);
  }
  return query.limit(pageSize + 1);
}

function pageCursor(docs) {
  if (docs.length <= pageSize) return null;
  const last = docs[pageSize - 1];
  return `${last.get("createdAt")}.${last.id}`;
}

const fields = new Map([
  ["list", ["cursor"]],
  ["get", ["id"]],
  ["publish", ["text", "requestId"]],
  ["like", ["id", "liked"]],
  ["comments", ["id", "cursor"]],
  ["comment", ["id", "text", "requestId"]],
  ["report", ["id"]],
]);

function createCommunityStories({firestore, clock = Date.now}) {
  const posts = firestore.collection("communityStories");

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
    if (action === "publish" || action === "comment") {
      const provider = context.auth?.token?.firebase?.sign_in_provider;
      if (!uid || !provider || provider === "anonymous") {
        throw new HttpsError("unauthenticated", "Sign in to publish or comment.");
      }
    }
    const memberKey = uid ? privateKey("auth", uid) : guestKey ? privateKey("guest", guestKey) : null;
    if (!memberKey && !["list", "get", "comments"].includes(action)) {
      throw new HttpsError("unauthenticated", "A community session is required.");
    }
    const likeRef = (ref) => ref.collection("reactions").doc(memberKey);

    if (action === "list") {
      const query = posts.where("createdAt", ">", clock() - lifetime);
      const {docs} = await orderedPage(query, data.cursor).get();
      const visible = docs.slice(0, pageSize);
      const likes = memberKey && visible.length ?
        await firestore.getAll(...visible.map((doc) => likeRef(doc.ref))) : [];
      const serverTime = clock();
      const items = visible.map((doc, index) => publicPost(doc.id, doc.data(), likes[index]?.exists === true))
        .filter((post) => post.expiresAt > serverTime);
      return {posts: items, nextCursor: pageCursor(docs), serverTime};
    }

    const id = action === "publish" ? privateKey("post", memberKey, data.requestId) : data.id;
    const ref = posts.doc(id);
    const text = allowed.includes("text") ? validateText(data.text, action === "publish" ? 500 : 300) : null;
    if (action === "like" && typeof data.liked !== "boolean") invalid();

    return firestore.runTransaction(async (tx) => {
      const snapshot = await tx.get(ref);
      let post = snapshot.data();

      if (action === "publish" && !snapshot.exists) {
        const createdAt = clock();
        post = {text, createdAt, expiresAt: createdAt + lifetime, likeCount: 0, commentCount: 0};
        tx.create(ref, post);
        return {post: publicPost(id, post, false), serverTime: createdAt};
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
        if (!report.exists) {
          tx.create(reportRef, {createdAt});
          // Private count lets moderators locate reported stories in Firestore.
          tx.update(ref, {reportCount: (post.reportCount || 0) + 1});
        }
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
      const result = {post: publicPost(id, post, action === "like" ? data.liked : liked), serverTime};
      if (action === "comment") {
        const commentId = privateKey("comment", memberKey, id, data.requestId);
        const commentRef = ref.collection("comments").doc(commentId);
        const existing = await tx.get(commentRef);
        const createdAt = clock();
        checkActive(post, createdAt);
        if (existing.exists && existing.get("text") !== text) invalid();
        if (!existing.exists) {
          tx.create(commentRef, {text, createdAt});
          tx.update(ref, {commentCount: ++post.commentCount});
        }
        result.post.commentCount = post.commentCount;
        result.comment = publicComment(commentId, existing.data() || {text, createdAt});
        result.serverTime = createdAt;
      } else if (action === "publish" && post.text !== text) {
        invalid();
      }
      return result;
    });
  };
}

module.exports = {createCommunityStories};
