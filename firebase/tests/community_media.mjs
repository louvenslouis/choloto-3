// firebase emulators:exec --only firestore,auth,storage,functions --project demo-choloto "node tests/community_media.mjs"
import assert from "node:assert/strict";
import {createRequire} from "node:module";
import {readFile} from "node:fs/promises";
import {setTimeout as delay} from "node:timers/promises";

const projectId = "demo-choloto";
assert.equal(process.env.GCLOUD_PROJECT, projectId);
for (const name of ["FIREBASE_AUTH_EMULATOR_HOST", "FIRESTORE_EMULATOR_HOST", "FIREBASE_STORAGE_EMULATOR_HOST"]) {
  assert.match(process.env[name], /^(127\.0\.0\.1|localhost):\d+$/);
}
const require = createRequire(new URL("../functions/index.js", import.meta.url));
const admin = require("firebase-admin");
const {createCommunityMedia} = require("./community_media");
const storageBucket = JSON.parse(process.env.FIREBASE_CONFIG || "{}").storageBucket || projectId + ".appspot.com";
assert.ok(storageBucket.startsWith(projectId + "."));
process.env.FIREBASE_CONFIG = JSON.stringify({projectId, storageBucket});
const {expireCommunityMedia} = require("./index");
assert.equal(expireCommunityMedia.__trigger.schedule.schedule, "* * * * *");
const db = admin.firestore();
const bucket = admin.storage().bucket();
const endpoint = "http://127.0.0.1:5001/demo-choloto/northamerica-northeast1/communityMedia";
const jpg = await readFile(new URL("../../assets/images/bg_bingo_-_Moyenne.jpeg", import.meta.url));
const auth = "http://" + process.env.FIREBASE_AUTH_EMULATOR_HOST;
async function signup(email) {
  const r = await fetch(auth + "/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo", {
    method: "POST", headers: {"Content-Type": "application/json"},
    body: JSON.stringify({...(email && {email, password: "demo-password"}), returnSecureToken: true}),
  });
  assert.equal(r.status, 200);
  return r.json();
}
const owner = await signup("author@community.test");
const other = await signup("other@community.test");
const anonymous = await signup();
const post = (actor, requestId, text = "", bytes = jpg, type = "image/jpeg") =>
  fetch(endpoint, {method: "POST", body: bytes, headers: {
    ...(actor && {Authorization: "Bearer " + actor.idToken}),
    "Content-Type": type, "Accept-Language": "cr", "X-Request-Id": requestId,
    "X-Community-Caption": Buffer.from(text).toString("base64"),
  }});
const get = (id) => fetch(endpoint + "?id=" + id);
async function check(response, expected) {
  const r = await response;
  if (r.status !== expected) assert.fail(r.status + " expected " + expected + " " + (await r.text()).slice(0, 250));
  return r;
}
const create = async (...args) => (await (await check(post(...args), 200)).json()).id;
const request = "stable-request-id-1234";
await check(fetch(endpoint, {method: "OPTIONS"}), 204);
for (const actor of [null, anonymous, {idToken: "invalid"}]) await check(post(actor, request), 401);
await check(get("a".repeat(64)), 404);
await check(post(owner, request, "", Buffer.from("invalid")), 400);
await check(post(owner, request, "", jpg, "audio/wav"), 400);
await check(post(owner, request, "a".repeat(501)), 400);
const ban = db.doc("communityBans/" + other.localId);
await ban.set({until: new Date(Date.now() + 3600000)});
await check(post(other, request), 403);
assert.equal((await db.collection("communityMediaExpiry").get()).size, 0);
const [id, retry] = await Promise.all([create(owner, request), create(owner, request)]);
assert.equal(retry, id);
await check(post(owner, request, "different"), 409);
const root = db.doc("communityFeed/" + id);
const content = root.collection("body").doc("post");
const data = (await content.get()).data();
assert.equal(data.text.trim(), "Foto");
assert.equal(data.uid, owner.localId);
assert.equal(data.media, "image");
assert.ok(JSON.stringify(data).length < 500);
const job = db.doc("communityMediaExpiry/" + data.mediaId);
const until = (await job.get()).get("deleteAt").toMillis();
assert.equal(until - (await root.get()).get("createdAt").toMillis(), 86400000);
const file = bucket.file("communityMedia/" + id + "/" + data.mediaId + ".jpg");
assert.deepEqual((await file.download())[0], jpg);
const guestRead = await check(get(id), 200);
assert.match(guestRead.headers.get("cache-control"), /no-store/);
assert.deepEqual(Buffer.from(await guestRead.arrayBuffer()), jpg);
const direct = "http://" + process.env.FIREBASE_STORAGE_EMULATOR_HOST + "/v0/b/" + storageBucket +
    "/o/" + encodeURIComponent(file.name) + "?alt=media";
for (const actor of [null, owner, other]) {
  const headers = actor ? {Authorization: "Firebase " + actor.idToken} : {};
  for (const method of ["GET", "DELETE"]) {
    const r = await fetch(direct, {method, headers});
    assert.ok([401, 403].includes(r.status), "no direct access: " + r.status);
  }
}
const bodyUrl = "http://" + process.env.FIRESTORE_EMULATOR_HOST + "/v1/projects/demo-choloto/databases/(default)/documents/" + content.path;
const patch = (actor, key, value) => fetch(bodyUrl + "?updateMask.fieldPaths=" + key, {
  method: "PATCH", headers: {Authorization: "Bearer " + actor.idToken, "Content-Type": "application/json"},
  body: JSON.stringify({fields: {[key]: {stringValue: value}}}),
});
await ban.delete();
await check(patch(other, "text", "forged"), 403);
await check(patch(owner, "mediaId", "a".repeat(20)), 403);
await check(patch(owner, "text", "Chans"), 200);
assert.equal(await create(owner, request), id);
assert.equal((await content.get()).get("text"), "Chans");
assert.equal((await job.get()).get("deleteAt").toMillis(), until);
const sweep = (when, storage = bucket) => createCommunityMedia({
  firestore: db, bucket: () => storage, clock: () => when,
}).sweep();
await sweep(until - 1);
assert.equal((await file.exists())[0], true);
assert.equal((await db.collection("communityMediaExpiry").get()).size, 1);
await root.update({createdAt: new Date(Date.now() - 86400001)});
await check(get(id), 404);
await check(post(owner, request), 404);
await assert.rejects(sweep(until, {file: () => ({delete: async () => { throw Error("offline"); }})}));
assert.equal((await job.get()).exists, true);
await sweep(until);
await sweep(until);
assert.equal((await job.get()).exists, false);
assert.equal((await content.get()).exists, false);
assert.equal((await file.exists())[0], false);

const removed = await create(owner, "early-removal-request", "⭐".repeat(500));
const removedRoot = db.doc("communityFeed/" + removed);
const removedBody = removedRoot.collection("body").doc("post");
const removedId = (await removedBody.get()).get("mediaId");
const removedFile = bucket.file("communityMedia/" + removed + "/" + removedId + ".jpg");
assert.equal((await removedFile.exists())[0], true);
await db.batch().update(removedRoot, {removed: true}).delete(removedBody).commit();
await check(get(removed), 404);
for (let i = 0; i < 60 && (await removedFile.exists())[0]; i++) await delay(250);
assert.equal((await removedFile.exists())[0], false);
await check(post(owner, "early-removal-request", "⭐".repeat(500)), 404);
// The deployed handler must also find an abandoned file after its feed entry
// has vanished. No dashboard or reader should be required to trigger cleanup.
const orphan = db.collection("communityMediaExpiry").doc();
const orphanFile = bucket.file("communityMedia/" + removed + "/" + orphan.id + ".jpg");
await orphan.set({id: removed, media: "image", deleteAt: new Date(Date.now() - 1000)});
await orphanFile.save(jpg, {resumable: false});
await expireCommunityMedia.run({});
assert.equal((await orphanFile.exists())[0], false);
assert.equal((await orphan.get()).exists, false);
console.log("Community media: binary storage, access, retries, moderation, 24h expiry and deletion passed.");
await admin.app().delete();
