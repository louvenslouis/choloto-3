const {HttpsError} = require("firebase-functions/v1/https");
const {orderedPage, pageCursor, pageSize, idPattern} = require("./community_paging");

const {lifetime, removedStory, purgeExpiredBatch} = require("./community_retention");
const day = 86400000;
function validId(id) {
  if (typeof id !== "string" || !idPattern.test(id)) {
    throw new HttpsError("invalid-argument", "Identifiant invalide.");
  }
  return id;
}

async function listPage(query, cursor, field, serialize, visible = () => true) {
  let next = orderedPage(query, cursor, field);
  const docs = [];
  while (docs.length <= pageSize) {
    const page = await next.get();
    docs.push(...page.docs.filter(visible));
    if (page.size <= pageSize) break;
    next = next.startAfter(page.docs[page.size - 1]);
  }
  return {items: docs.slice(0, pageSize).map(serialize), nextCursor: pageCursor(docs, field)};
}

function contentRow(doc) {
  const {text, createdAt, ownerKey, commentCount, reportCount, reportVersion} = doc.data();
  return {id: doc.id, text, createdAt, authorRef: ownerKey?.slice(0, 8) || null,
    commentCount: commentCount || 0, reportCount: reportCount || 0, reportVersion: reportVersion ?? reportCount ?? 0};
}

function createCommunityModeration({firestore, clock = Date.now}) {
  const posts = firestore.collection("communityStories");
  const bans = firestore.collection("communitySuspensions");
  return async (data, context) => {
    const token = context.auth?.token;
    if (!context.auth?.uid || !(token?.admin === true ||
        (token?.email_verified === true && token.email?.toLowerCase() === "sanonmaeva064@gmail.com"))) {
      throw new HttpsError("permission-denied", "Accès administrateur requis.");
    }
    const action = data?.action;
    if (action === "purgeExpired") {
      // Only the server clock determines eligibility; clients cannot submit a cutoff or path.
      if (Object.keys(data).length !== 1) throw new HttpsError("invalid-argument", "Paramètres invalides.");
      return purgeExpiredBatch(firestore, clock());
    }
    if (action === "posts") {
      const reported = data.reported === true;
      const query = reported ? posts.where("reportCount", ">", 0) : posts.where("createdAt", ">", clock() - lifetime);
      const page = await listPage(query, data.cursor, reported ? "reportCount" : "createdAt",
        (doc) => ({...contentRow(doc), expiresAt: doc.get("expiresAt")}),
        (doc) => doc.get("expiresAt") > clock() && !doc.get("removedAt"));
      const serverTime = clock();
      return {...page, items: page.items.filter((item) => item.expiresAt > serverTime), serverTime};
    }
    if (action === "suspensions") {
      return listPage(bans.where("until", ">", clock()), data.cursor, "until", (doc) => ({
        id: doc.id, until: doc.get("until"), startedAt: doc.get("startedAt"),
      }));
    }
    if (action === "lift") {
      const ref = bans.doc(validId(data.id));
      // A stale dashboard must not lift a newer suspension of the same author.
      await firestore.runTransaction(async (tx) => {
        const current = await tx.get(ref);
        if (!current.exists) return;
        if (current.get("until") !== data.until) throw new HttpsError("aborted", "La suspension a changé. Actualisez la liste.");
        tx.delete(ref);
      });
      return {done: true};
    }
    const ref = posts.doc(validId(data?.id));
    if (action === "comments") {
      const post = await ref.get();
      if (!post.exists || post.get("removedAt") || post.get("expiresAt") <= clock()) {
        throw new HttpsError("not-found", "Publication indisponible.");
      }
      const expiresAt = post.get("expiresAt");
      const page = await listPage(ref.collection("comments"), data.cursor, "createdAt",
        (doc) => ({...contentRow(doc), expiresAt}));
      const serverTime = clock();
      if (expiresAt <= serverTime) throw new HttpsError("not-found", "Publication indisponible.");
      return {...page, serverTime};
    }
    if (!["remove", "suspend", "resolve"].includes(action)) {
      throw new HttpsError("invalid-argument", "Action inconnue.");
    }
    const commentRef = data.commentId == null ? null : ref.collection("comments").doc(validId(data.commentId));
    return firestore.runTransaction(async (tx) => {
      const post = await tx.get(ref);
      if (!post.exists) throw new HttpsError("not-found", "Publication introuvable.");
      if (post.get("removedAt") || post.get("expiresAt") <= clock()) {
        if (post.get("removedAt") && action === "remove") return {done: true};
        throw new HttpsError("not-found", "Publication indisponible.");
      }
      const target = commentRef ? await tx.get(commentRef) : post;
      if (!target.exists) throw new HttpsError("not-found", "Contenu introuvable.");
      const now = clock();
      if (action === "resolve") {
        if (commentRef) throw new HttpsError("failed-precondition", "Publication indisponible.");
        if (!post.get("reportCount") || (post.get("reportVersion") ?? post.get("reportCount")) !== data.reportVersion) {
          throw new HttpsError("aborted", "Les signalements ont changé. Actualisez la liste.");
        }
        tx.update(ref, {reportCount: 0, reportVersion: data.reportVersion});
      } else if (action === "suspend") {
        const key = target.get("ownerKey");
        if (!key) throw new HttpsError("failed-precondition", "Auteur inconnu pour ce contenu.");
        const until = now + data.days * day;
        if (!Number.isSafeInteger(data.days) || data.days < 1 || !Number.isFinite(new Date(until).getTime())) {
          throw new HttpsError("invalid-argument", "Nombre de jours invalide.");
        }
        const banRef = bans.doc(key);
        const existing = await tx.get(banRef);
        if (existing.get("until") > now) throw new HttpsError("already-exists", "Cet auteur est déjà suspendu.");
        tx.set(banRef, {startedAt: now, until, appliedBy: context.auth.uid});
      } else if (!target.get("removedAt")) {
        const ownerKey = target.get("ownerKey");
        // Erase the text and all fields used by feed and moderation queries.
        tx.set(target.ref, commentRef ? {removedAt: now, ...(ownerKey ? {ownerKey} : {})} :
          removedStory(post.data(), now));
        if (commentRef) {
          tx.update(ref, {commentCount: Math.max(0, (post.get("commentCount") || 0) - 1)});
        }
      }
      return {done: true};
    });
  };
}

module.exports = {createCommunityModeration};
