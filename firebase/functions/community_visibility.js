const {createHash} = require("node:crypto");
const {FieldValue, Timestamp} = require("firebase-admin/firestore");
const {lifetime} = require("./community_retention");

// Only visit this author's bodies, never the whole feed. A manual lift and
// an automatic suspension can deliver events out of order, so read the
// current ban in the same transaction as each batch of visibility changes.
async function syncCommunityVisibility(change) {
  const ban = change.after.ref;
  const db = ban.firestore;
  const pageSize = 100;
  const bodies = db.collectionGroup("body").where("uid", "==", ban.id).select("uid").limit(pageSize);
  let cursor;
  do {
    const query = cursor ? bodies.startAfter(cursor) : bodies;
    cursor = await db.runTransaction(async (tx) => {
      const current = await tx.get(ban);
      const until = current.get("until");
      if (current.exists && !(until instanceof Timestamp)) return;
      const page = await tx.get(query);
      const posts = page.docs
        .filter((doc) => /^communityFeed\/[a-f0-9]{64}\/body\/post$/.test(doc.ref.path))
        .map((doc) => doc.ref.parent.parent);
      const roots = posts.length ? await tx.getAll(...posts) : [];
      const now = Date.now();
      for (const root of roots) {
        const created = root.get("createdAt");
        const removed = root.get("removed");
        if (!(created instanceof Timestamp) || removed === true) continue;
        const expires = created.toMillis() + lifetime;
        if (expires <= now) continue;
        const previous = root.get("suspendedUntil");
        if (until && until.toMillis() > now) {
          // Old readers require removed == false. Only true marks a post
          // for destructive cleanup. Null leaves it available to moderators.
          const suspendedUntil = Timestamp.fromMillis(Math.min(until.toMillis(), expires));
          const ownerTag = createHash("sha256").update("community-owner:" + root.id + ":" + ban.id).digest("hex");
          if (removed === null && suspendedUntil.isEqual(previous) && root.get("ownerTag") === ownerTag) continue;
          tx.update(root.ref, {removed: null, suspendedUntil, ownerTag});
        } else if (removed === null && previous instanceof Timestamp) {
          tx.update(root.ref, {removed: false, suspendedUntil: FieldValue.delete(), ownerTag: FieldValue.delete()});
        }
      }
      return page.size === pageSize ? page.docs.at(-1) : null;
    });
  } while (cursor);
}

module.exports = {syncCommunityVisibility};
