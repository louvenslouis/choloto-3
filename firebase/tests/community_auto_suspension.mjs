// firebase emulators:exec --only firestore --project demo-choloto "node tests/community_auto_suspension.mjs"
// Run with Firestore alone to control event order, retries and concurrent delivery.
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {createRequire} from "node:module";

assert.equal(process.env.GCLOUD_PROJECT, "demo-choloto");
assert.match(process.env.FIRESTORE_EMULATOR_HOST, /^(127\.0\.0\.1|localhost):\d+$/);
const require = createRequire(new URL("../functions/index.js", import.meta.url));
const admin = require("firebase-admin");
const {onCommunityReportCreated: trigger, syncCommunityVisibility} = require("./index");
const db = admin.firestore();
const {Timestamp, FieldValue} = admin.firestore;
const hash = (s) => createHash("sha256").update(s).digest("hex");
const day = 86400000;
const owner = "story-owner";
const ban = db.doc("communityBans/" + owner);
const exists = async (ref) => (await ref.get()).exists;

async function story(label) {
  const ref = db.doc("communityFeed/" + hash(label));
  const body = ref.collection("body").doc("post");
  const receipt = ref.collection("review").doc("autoSuspension");
  const review = ref.collection("review").doc("reports");
  await db.batch().create(ref, {removed: false, createdAt: FieldValue.serverTimestamp()})
    .create(body, {uid: owner, text: label}).commit();
  async function report(uid, member = true) {
    const key = "m" + hash(ref.id + ":" + uid);
    const doc = ref.collection("reports").doc(key);
    const createdAt = FieldValue.serverTimestamp();
    await doc.create({createdAt, ...(member && {memberAt: createdAt})});
    return doc.get();
  }
  return {ref, body, review, receipt, report};
}

try {
  const post = await story("Pending reports");
  const old = await post.report("older-client", false);
  const first = await post.report("one");
  const second = await post.report("two");
  await trigger.run(await post.report(owner));
  await trigger.run(old);
  await trigger.run(first);
  await trigger.run(second);
  assert.equal(await exists(ban), false);
  await post.review.set({resolvedCount: 4});
  await trigger.run(second); // Delayed event after a moderator resolved the reports.
  await trigger.run(await post.report("three"));
  await trigger.run(await post.report("four"));
  assert.equal(await exists(ban), false);
  assert.equal(await exists(post.receipt), false);
  const other = await story("Same author, unrelated story");
  await trigger.run(await other.report("five"));
  assert.equal(await exists(ban), false);
  const third = await post.report("five");
  await Promise.all([trigger.run(third), trigger.run(third)]);
  const decision = (await ban.get()).data();
  assert.equal(decision.appliedBy, "automatic");
  assert.equal(decision.until.toMillis() - decision.startedAt.toMillis(), day);
  assert.equal(await exists(post.receipt), true);
  assert.deepEqual((await post.review.get()).data(), {resolvedCount: 4});
  await ban.delete();
  await trigger.run(third);
  await trigger.run(await post.report("six"));
  assert.equal(await exists(ban), false, "a moderator's lift is final for this story");

  const now = Date.now();
  const manual = {startedAt: Timestamp.fromMillis(now), until: Timestamp.fromMillis(now + 7 * day)};
  await ban.create(manual);
  await other.report("six");
  const last = await other.report("seven");
  await trigger.run(last);
  assert.deepEqual((await ban.get()).data(), manual);
  await ban.delete();
  await trigger.run(last);
  assert.equal(await exists(ban), false);

  const fresh = await story("Expired ban");
  await ban.set({startedAt: Timestamp.fromMillis(now - day - 1), until: Timestamp.fromMillis(now - 1)});
  await fresh.report("one");
  await fresh.report("two");
  await trigger.run(await fresh.report("three"));
  assert.ok((await ban.get()).get("until").toMillis() >= now + day);
  await ban.delete();

  for (const state of ["expired", "removed", "missing body", "missing post"]) {
    const current = await story(state);
    await current.report("one");
    await current.report("two");
    const event = await current.report("three");
    if (state === "expired") await current.ref.update({createdAt: new Date(now - day)});
    if (state === "removed") await current.ref.update({removed: true});
    if (state === "missing body") await current.body.delete();
    if (state === "missing post") await current.ref.delete();
    await trigger.run(event);
    assert.equal(await exists(ban), false, state);
    assert.equal(await exists(current.receipt), false, state);
  }
  // More than one page of the same author's stories. The group index must
  // not affect other authors, similarly named collections or deleted posts.
  const many = db.batch();
  const live = Array.from({length: 103}, (_, i) => db.doc("communityFeed/" + hash("live-" + i)));
  const unrelated = db.doc("communityFeed/" + hash("unrelated"));
  const elsewhere = db.doc("anotherCollection/" + hash("elsewhere"));
  for (const ref of [...live, unrelated, elsewhere]) {
    many.create(ref, {removed: false, createdAt: Timestamp.fromMillis(now)});
    many.create(ref.collection("body").doc("post"), {uid: ref === unrelated ? "another-owner" : owner});
  }
  await many.create(ban, manual).commit();
  const applied = {after: await ban.get()};
  await syncCommunityVisibility.run(applied);
  for (const root of await db.getAll(...live)) {
    assert.equal(root.get("removed"), null);
    assert.equal(root.get("suspendedUntil").toMillis(), now + day);
    assert.equal(root.get("ownerTag"), hash("community-owner:" + root.id + ":" + owner));
  }
  for (const ref of [unrelated, elsewhere, db.doc("communityFeed/" + hash("expired"))]) {
    assert.equal((await ref.get()).get("removed"), false);
  }
  const unchanged = (await live[0].get()).updateTime;
  await syncCommunityVisibility.run(applied);
  assert.ok(unchanged.isEqual((await live[0].get()).updateTime));
  await live[0].update({removed: true});
  await ban.delete();
  await syncCommunityVisibility.run(applied); // Out-of-order callback after lift.
  assert.equal((await live[0].get()).get("removed"), true);
  for (const root of await db.getAll(...live.slice(1))) {
    assert.deepEqual(root.data(), {removed: false, createdAt: Timestamp.fromMillis(now)});
  }
  assert.equal((await db.doc("communityFeed/" + hash("removed")).get()).get("removed"), true);
  console.log("Visibility across pages, stale notifications, early lift and permanent deletion passed.");
  console.log("Community report threshold, concurrent delivery, resolution, lifts and inactive stories passed.");
} finally {
  await admin.app().delete();
}
