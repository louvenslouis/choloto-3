const {test} = require("node:test");
const assert = require("node:assert/strict");
const {createHash} = require("node:crypto");
const {FieldPath} = require("firebase-admin/firestore");
const {createCommunityStories} = require("../community_stories");

const key = n => n.toString(16).padStart(64, "0");
const now = 100000;
const context = {auth: {uid: "reader", token: {firebase: {sign_in_provider: "password"}}}};
const reader = createHash("sha256").update(JSON.stringify(["auth", "reader"])).digest("hex");

function fixture(owners, suspended = [], liked = []) {
  const stats = {direct: 0, queries: [], matches: 0};
  const ref = (path) => ({
    path, id: path.split("/").at(-1),
    collection: name => ({doc: id => ref(path + "/" + name + "/" + id)}),
  });
  const posts = owners.map((ownerKey, n) => {
    const fields = {ownerKey, text: "post", createdAt: now - n, expiresAt: now + 1000, likeCount: 1, commentCount: 0};
    return {id: key(n), ref: ref("communityStories/" + key(n)), get: k => fields[k], data: () => fields};
  });
  const stored = new Set([
    ...suspended.map(id => "communitySuspensions/" + id),
    ...liked.map(n => posts[n].ref.path + "/reactions/" + reader),
  ]);
  const snapshot = doc => ({
    ref: doc, id: doc.id, exists: stored.has(doc.path),
    get: field => field === "until" && stored.has(doc.path) ? now + 1000 : undefined,
  });
  const query = {
    where() {return this;}, orderBy() {return this;}, limit() {return this;},
    startAfter() {return this;},
    get: () => ({docs: posts, size: posts.length}),
  };
  const lookups = name => ({
    doc: id => ref(name + "/" + id),
    where(field, op, refs) {
      assert.ok(field.isEqual(FieldPath.documentId()));
      assert.equal(op, "in");
      assert.ok(refs.length && refs.length <= 30);
      const docs = refs.map(snapshot).filter(doc => doc.exists).reverse();
      return {select: () => ({get: () => {
        stats.queries.push([name, refs.length]);
        stats.matches += docs.length;
        return {docs};
      }})};
    },
  });
  const firestore = {
    collection: name => name === "communityStories" ? query : lookups(name),
    collectionGroup: lookups,
    getAll(...args) {
      const docs = args.filter(arg => arg.path);
      stats.direct += docs.length;
      return docs.map(snapshot);
    },
  };
  return {call: createCommunityStories({firestore, clock: () => now}), stats, firestore};
}

test("a full legacy story page checks only matching suspensions and likes by exact document path", async () => {
  const owners = Array.from({length: 31}, (_, i) => key(100 + i));
  const {call, stats} = fixture(owners, [], [0, 12, 29, 30]);
  const page = await call({action: "list"}, context);
  assert.equal(page.posts.length, 30);
  assert.equal(page.nextCursor, (now - 29) + "." + key(29));
  assert.deepEqual(page.posts.filter(p => p.liked).map(p => p.id), [key(0), key(12), key(29)]);
  assert.equal(stats.direct, 0);
  assert.equal(stats.matches, 3);
  assert.deepEqual(stats.queries, [["communitySuspensions", 30], ["communitySuspensions", 1], ["reactions", 30]]);
});

test("suspensions exclude other authors before loading likes, preserving old posts and the author's own view", async () => {
  const {call, stats} = fixture([key(40), reader, key(40), undefined], [key(40), reader], [0, 1, 2]);
  const feed = await call({action: "list"}, context);
  assert.deepEqual(feed.posts.map(p => [p.id, p.liked, p.isMine]), [[key(1), true, true], [key(3), false, undefined]]);
  const publicFeed = await call({action: "list"}, {});
  assert.deepEqual(publicFeed.posts.map(p => p.id), [key(3)]);
  assert.deepEqual(stats.queries, [["communitySuspensions", 1], ["reactions", 2], ["communitySuspensions", 2]]);
});

test("a missing collection group index falls back to exact reaction reads without losing likes", async () => {
  const {call, stats, firestore} = fixture([undefined, undefined], [], [1]);
  firestore.collectionGroup = () => ({
    where: () => ({select: () => ({get: async () => {throw Object.assign(Error("index"), {code: 9});}})}),
  });
  const feed = await call({action: "list"}, context);
  assert.deepEqual(feed.posts.map(p => p.liked), [false, true]);
  assert.equal(stats.direct, 2);
});
