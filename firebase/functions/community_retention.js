const {createHash} = require("node:crypto");

const lifetime = 24 * 60 * 60 * 1000;
const sweepPageSize = 8;

function statisticsRef(story) {
  // A retried request from an older client still maps to the same receipt,
  // without saving its public link, request token, or account in the statistics.
  const key = createHash("sha256").update("community-stats:" + story.id).digest("hex");
  return story.firestore.collection("communityStoryStats").doc(key);
}

function publicationDay(post) {
  if (post.publicationDay) return post.publicationDay;
  if (Number.isFinite(post.createdAt)) return new Date(post.createdAt).toISOString().slice(0, 10);
  return null; // Older manually removed stories did not retain their creation date.
}

function removedStory(post, now) {
  const day = publicationDay(post);
  return {
    removedAt: now,
    ...(day && {publicationDay: day}),
    ...(post.ownerKey && {ownerKey: post.ownerKey}),
    likeCount: post.likeCount || 0,
    commentCount: post.commentCount || 0,
    reportVersion: post.reportVersion ?? post.reportCount ?? 0,
  };
}

async function purgeStory(ref, cutoff) {
  const db = ref.firestore;
  const stats = statisticsRef(ref);
  const ready = await db.runTransaction(async (tx) => {
    const [story, archived] = await tx.getAll(ref, stats);
    const post = story.data();
    if (!post || !(post.expiresAt <= cutoff || post.removedAt <= cutoff)) return false;
    if (!archived.exists) {
      // Count individual records in the same snapshot as the parent. This also
      // recovers dismissed reports and moderated comments from historical data.
      const [likes, comments, reports] = await Promise.all(["reactions", "comments", "reports"].map(async (collection) =>
        (await tx.get(ref.collection(collection).count())).data().count));
      const day = publicationDay(post);
      tx.create(stats, {
        ...(day && {publicationDay: day}),
        publications: 1,
        likes: Math.max(likes, post.likeCount || 0),
        comments: Math.max(comments, post.commentCount || 0),
        reports: Math.max(reports, post.reportVersion || post.reportCount || 0),
      });
      // If a worker stops halfway through clearing descendants, the next
      // invocation can find the parent and resume without changing the totals.
      tx.set(ref, {removedAt: post.removedAt ?? cutoff});
    }
    return true;
  });
  if (!ready) return;
  const collections = new Set(["comments", "reactions", "reports"]);
  for (const collection of await ref.listCollections()) collections.add(collection.id);
  for (const name of collections) await db.recursiveDelete(ref.collection(name));
  await ref.delete();
}

// The dashboard requests one batch at a time. A new visit can resume from
// the remaining Firestore documents even if another tab stopped mid-cleanup.
async function purgeExpiredBatch(db, cutoff) {
  const posts = db.collection("communityStories");
  const pages = await Promise.all(["removedAt", "expiresAt"].map((field) =>
    posts.where(field, "<=", cutoff).orderBy(field).select(field).limit(sweepPageSize + 1).get()));
  const candidates = new Map();
  for (const page of pages) {
    for (const doc of page.docs) candidates.set(doc.id, doc.ref);
  }
  const batch = Array.from(candidates.values()).slice(0, sweepPageSize);
  const results = await Promise.allSettled(batch.map((ref) => purgeStory(ref, cutoff)));
  for (const result of results) {
    if (result.status === "rejected") throw result.reason;
  }
  return {hasMore: candidates.size > sweepPageSize};
}

module.exports = {purgeExpiredBatch, lifetime, removedStory, statisticsRef};
