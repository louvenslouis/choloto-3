// firebase emulators:exec --only firestore,auth,storage,functions --project demo-choloto "node tests/community_media.mjs"
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {createRequire} from "node:module";
import {readFile} from "node:fs/promises";
import {setTimeout as delay} from "node:timers/promises";
import {gzipSync} from "node:zlib";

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
const functions = require("./index");
assert.equal(Object.hasOwn(functions, "expireCommunityMedia"), false);
const db = admin.firestore();
const bucket = admin.storage().bucket();
const jobs = db.collection("communityMediaExpiry");
const endpoint = "http://127.0.0.1:5001/demo-choloto/northamerica-northeast1/communityMedia";
const jpg = await readFile(new URL("../../assets/images/bg_bingo_-_Moyenne.jpeg", import.meta.url));
const auth = "http://" + process.env.FIREBASE_AUTH_EMULATOR_HOST;
async function account(email, action = "signUp") {
  const r = await fetch(auth + "/identitytoolkit.googleapis.com/v1/accounts:" + action + "?key=demo", {
    method: "POST", headers: {"Content-Type": "application/json"},
    body: JSON.stringify({...(email && {email, password: "demo-password"}), returnSecureToken: true}),
  });
  assert.equal(r.status, 200);
  return r.json();
}
const owner = await account("author@community.test");
const other = await account("other@community.test");
const anonymous = await account();
const post = (actor, requestId, text = "", bytes = jpg, type = "image/jpeg") =>
  fetch(endpoint, {method: "POST", body: bytes, headers: {
    ...(actor && {Authorization: "Bearer " + actor.idToken}),
    "Content-Type": type, "Accept-Language": "cr", "X-Request-Id": requestId,
    "X-Community-Caption": Buffer.from(text).toString("base64"),
  }});
const get = (id, actor) => fetch(endpoint + "?id=" + id, actor && {
  headers: {Authorization: "Bearer " + actor.idToken},
});
async function check(response, expected) {
  const r = await response;
  if (r.status !== expected) assert.fail(r.status + " expected " + expected + " " + (await r.text()).slice(0, 250));
  return r;
}
const create = async (...args) => (await (await check(post(...args), 200)).json()).id;
async function waitForDeletion(file) {
  for (let i = 0; i < 60 && (await file.exists())[0]; i++) await delay(250);
  assert.equal((await file.exists())[0], false, file.name);
}
async function abandonedUpload(id, deleteAt) {
  const job = jobs.doc();
  const file = bucket.file("communityMedia/" + id + "/" + job.id + ".jpg");
  await job.create({id, media: "image", deleteAt});
  await file.save(jpg, {resumable: false});
  return {job, file};
}
async function assertPending(upload, pending) {
  assert.equal((await upload.job.get()).exists, pending, upload.job.path);
  assert.equal((await upload.file.exists())[0], pending, upload.file.name);
}
const request = "stable-request-id-1234";
await check(fetch(endpoint, {method: "OPTIONS"}), 204);
await check(fetch(endpoint + "?voice=gzip", {method: "HEAD"}), 204);
for (const actor of [null, anonymous, {idToken: "invalid"}]) await check(post(actor, request), 401);
await check(get("a".repeat(64)), 404);
await check(post(owner, request, "", Buffer.from("invalid")), 400);
await check(post(owner, request, "", jpg, "audio/wav"), 400);
await check(post(owner, request, "", jpg, "application/gzip"), 400);
await check(post(owner, request, "", gzipSync(jpg), "application/gzip"), 400);
await check(post(owner, request, "", gzipSync(Buffer.alloc(480045)), "application/gzip"), 400);
await check(post(owner, request, "a".repeat(501)), 400);
const ban = db.doc("communityBans/" + other.localId);
const suspendedUntil = Date.now() + 3600000;
await ban.set({until: new Date(suspendedUntil)});
assert.deepEqual(await (await check(post(other, request), 403)).json(), {
  code: "permission-denied", suspendedUntil,
});
await ban.update({appliedBy: "automatic"});
assert.deepEqual(await (await check(post(other, request), 403)).json(), {
  code: "permission-denied", suspendedUntil, automaticSuspension: true,
});
assert.equal((await jobs.get()).size, 0);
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
const job = jobs.doc(data.mediaId);
assert.equal((await job.get()).exists, false, "a published file no longer needs an upload job");
const publishedAt = (await root.get()).get("createdAt");
for (const attempt of (await jobs.get()).docs) {
  // Concurrent retries may both upload before either has committed.
  assert.equal(attempt.get("id"), id);
  assert.notEqual(attempt.id, data.mediaId);
  assert.ok(attempt.get("deleteAt").toMillis() > Date.now());
}
const file = bucket.file("communityMedia/" + id + "/" + data.mediaId + ".jpg");
assert.deepEqual((await file.download())[0], jpg);
const guestRead = await check(get(id), 200);
assert.match(guestRead.headers.get("cache-control"), /no-store/);
assert.deepEqual(Buffer.from(await guestRead.arrayBuffer()), jpg);
// A suspended story remains available to its author and to moderation only.
const moderator = await account("media-moderator@community.test");
await admin.auth().setCustomUserClaims(moderator.localId, {admin: true});
const staff = await account(moderator.email, "signInWithPassword");
const unverified = await account("sanonmaeva064@gmail.com");
await admin.auth().updateUser(unverified.localId, {emailVerified: true});
const verified = await account(unverified.email, "signInWithPassword");
const masked = {removed: null, suspendedUntil: new Date(Date.now() + 3600000)};
await root.update(masked);
for (const actor of [undefined, anonymous, other, unverified, {idToken: "invalid"}]) {
  await check(get(id, actor), 404);
}
for (const actor of [owner, staff, verified]) {
  const image = await check(get(id, actor), 200);
  assert.deepEqual(Buffer.from(await image.arrayBuffer()), jpg);
}
await root.update({suspendedUntil: new Date(Date.now() - 1000)});
await check(get(id), 200);
await root.update({removed: false, suspendedUntil: admin.firestore.FieldValue.delete()});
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
const legacyKey = createHash("sha256").update(JSON.stringify(["auth", other.localId])).digest("hex");
const legacyBan = db.doc("communitySuspensions/" + legacyKey);
await legacyBan.set({until: suspendedUntil, appliedBy: "automatic"});
await check(post(other, request), 403);
await legacyBan.delete();
await check(patch(other, "text", "forged"), 403);
await check(patch(owner, "mediaId", "a".repeat(20)), 403);
await check(patch(owner, "text", "Chans"), 200);
assert.equal(await create(owner, request), id);
assert.equal((await content.get()).get("text"), "Chans");
assert.ok((await root.get()).get("createdAt").isEqual(publishedAt));
assert.equal((await job.get()).exists, false);
// The new upload and a losing attempt can have the same post ID. A pending
// upload must remain untouched until its grace period has elapsed.
const loser = await abandonedUpload(id, new Date(Date.now() - 1000));
const pending = await abandonedUpload(id, new Date(Date.now() + 600000));
assert.equal(await create(owner, request), id);
await assertPending(loser, true);
await check(post(null, request), 401);
await assertPending(loser, true);
const removed = await create(owner, "early-removal-request", "⭐".repeat(500));
await assertPending(loser, false);
await assertPending(pending, true);
assert.equal((await content.get()).get("mediaId"), data.mediaId);
assert.deepEqual(Buffer.from(await (await check(get(id), 200)).arrayBuffer()), jpg);

// A 24-hour job left by the previous backend still points at the winning
// object. Access expires independently of the dashboard's next cleanup.
await job.create({id, media: "image", deleteAt: new Date(Date.now() - 1)});
await root.update({...masked, createdAt: new Date(Date.now() - 86400001)});
await check(get(id), 404);
await check(get(id, owner), 404);
await check(get(id, staff), 404);
await check(post(owner, request), 404);
const removedRoot = db.doc("communityFeed/" + removed);
const removedBody = removedRoot.collection("body").doc("post");
const removedId = (await removedBody.get()).get("mediaId");
const removedFile = bucket.file("communityMedia/" + removed + "/" + removedId + ".jpg");
assert.equal((await removedFile.exists())[0], true);
await removedRoot.update({...masked, removed: true});
await check(get(removed, staff), 404);
await check(get(removed, owner), 404);
await db.batch().update(removedRoot, {removed: true}).delete(removedBody).commit();
await check(get(removed), 404);
await waitForDeletion(removedFile);
await check(post(owner, "early-removal-request", "⭐".repeat(500)), 404);
await removedRoot.delete();
const orphan = await abandonedUpload(removed, new Date(Date.now() - 1000));

// A compressed upload and a legacy WAV retry must identify the same recording.
const wav = Buffer.alloc(16044);
wav.write("RIFF");
wav.writeUInt32LE(wav.length - 8, 4);
wav.write("WAVEfmt ", 8);
wav.writeUInt32LE(16, 16);
wav.writeUInt16LE(1, 20);
wav.writeUInt16LE(1, 22);
wav.writeUInt32LE(8000, 24);
wav.writeUInt32LE(16000, 28);
wav.writeUInt16LE(2, 32);
wav.writeUInt16LE(16, 34);
wav.write("data", 36);
wav.writeUInt32LE(wav.length - 44, 40);
wav.writeInt16LE(-1234, 128);
const voiceKey = "gzip-voice-request-1234";
const compressed = gzipSync(wav);
for (const actor of [null, anonymous]) {
  await check(post(actor, voiceKey, "", compressed, "application/gzip"), 401);
}
const voiceId = await create(owner, voiceKey, "", compressed, "application/gzip");
await assertPending(orphan, false);
await assertPending(pending, true);
assert.equal((await job.get()).exists, false);
assert.equal((await content.get()).get("mediaId"), data.mediaId);
assert.equal((await file.exists())[0], true);
// The dashboard marks the post removed and deletes body/post. Only the
// deletion trigger should then remove the file, even when no job remains.
await root.update({removed: true});
await content.delete();
await waitForDeletion(file);
assert.equal(await create(owner, voiceKey, "", wav, "audio/wav"), voiceId);
const voiceBody = db.doc("communityFeed/" + voiceId + "/body/post");
const voice = (await voiceBody.get()).data();
assert.equal(voice.durationMs, 1000);
assert.equal(voice.text.trim(), "Nòt vokal");
const voiceFile = bucket.file("communityMedia/" + voiceId + "/" + voice.mediaId + ".wav");
const [metadata] = await voiceFile.getMetadata();
assert.equal(metadata.contentEncoding, "gzip");
assert.ok(Number(metadata.size) < wav.length);
const playback = await check(get(voiceId), 200);
assert.match(playback.headers.get("content-type"), /^audio\/wav/);
assert.equal(playback.headers.get("content-encoding"), null);
assert.deepEqual(Buffer.from(await playback.arrayBuffer()), wav);
for (const encoding of ["gzip", "identity"]) {
  const audio = await check(fetch(endpoint + "?id=" + voiceId + "&voice=gzip", {
    headers: {"Accept-Encoding": encoding},
  }), 200);
  assert.equal(audio.headers.get("content-encoding"), encoding === "gzip" ? "gzip" : null);
  assert.deepEqual(Buffer.from(await audio.arrayBuffer()), wav);
}
// A burst of abandoned attempts cannot make one publication drain the queue.
const backlog = [];
for (let i = 0; i < 5; i++) {
  backlog.push(await abandonedUpload(removed, new Date(Date.now() - 10000 + i * 1000)));
}
const oldId = await create(owner, "plain-voice-request-1234", "", wav, "audio/wav");
for (const [i, upload] of backlog.entries()) await assertPending(upload, i >= 4);
await create(owner, "next-media-request-1234");
await assertPending(backlog[4], false);
await assertPending(pending, true);
await db.doc("communityFeed/" + voiceId).update(masked);
await check(fetch(endpoint + "?id=" + voiceId + "&voice=gzip"), 404);
const privateAudio = await check(fetch(endpoint + "?id=" + voiceId + "&voice=gzip", {
  headers: {Authorization: "Bearer " + owner.idToken, "Accept-Encoding": "gzip"},
}), 200);
assert.equal(privateAudio.headers.get("content-encoding"), "gzip");
assert.deepEqual(Buffer.from(await privateAudio.arrayBuffer()), wav);
const plain = await check(fetch(endpoint + "?id=" + oldId + "&voice=gzip"), 200);
assert.equal(plain.headers.get("content-encoding"), null);
assert.deepEqual(Buffer.from(await plain.arrayBuffer()), wav);
await voiceBody.parent.parent.update({createdAt: new Date(Date.now() - 86400001)});
await check(get(voiceId), 404);
assert.equal((await voiceFile.exists())[0], true);
await voiceBody.parent.parent.update({removed: true});
await voiceBody.delete();
await waitForDeletion(voiceFile);

// Storage can persist the bytes and lose the acknowledgement before Firestore
// publishes the post. Retry through the real endpoint with the same request ID.
const interruptedAt = Date.now();
const interruptedKey = "interrupted-save-request";
let interrupted;
const fault = createCommunityMedia({
  firestore: db, auth: admin.auth(), clock: () => interruptedAt,
  bucket: () => ({
    file: (path) => ({
      async save(bytes, options) {
        const file = bucket.file(path);
        const job = jobs.doc(path.split("/").at(-1).split(".")[0]);
        interrupted = {job, file, beforeSave: await job.get()};
        await file.save(bytes, options);
        throw new Error("Simulated lost upload acknowledgement");
      },
    }),
  }),
});
const headers = {Authorization: "Bearer " + owner.idToken, "X-Request-Id": interruptedKey, "Content-Type": "image/jpeg"};
let status;
await fault.http({method: "POST", rawBody: jpg, get: (key) => headers[key]}, {
  set() {}, status(code) { status = code; return this; }, json() {},
});
assert.equal(status, 503);
assert.equal(interrupted.beforeSave.get("deleteAt").toMillis(), interruptedAt + 600000);
await assertPending(interrupted, true);
const recoveryRoot = db.doc("communityFeed/" + interrupted.beforeSave.get("id"));
assert.equal((await recoveryRoot.get()).exists, false);
await interrupted.job.update({deleteAt: new Date(Date.now() - 1)});
assert.equal(await create(owner, interruptedKey), recoveryRoot.id);
await assertPending(interrupted, false);
assert.deepEqual(Buffer.from(await (await check(get(recoveryRoot.id), 200)).arrayBuffer()), jpg);

// A failed delete must not invalidate a new post or prevent the rest of
// the batch from being cleaned. A later upload can reclaim the failed job.
const now = Date.now();
const failed = await abandonedUpload(removed, new Date(now - 2000));
const sibling = await abandonedUpload(removed, new Date(now - 1000));
const flaky = createCommunityMedia({
  firestore: db, auth: admin.auth(), clock: () => now,
  bucket: () => ({
    file: path => path === failed.file.name ?
      {delete: async () => { throw new Error("Simulated Storage outage"); }} : bucket.file(path),
  }),
});
const otherHeaders = {...headers, "X-Request-Id": "publication-with-delete-failure"};
let accepted;
await flaky.http({method: "POST", rawBody: jpg, get: key => otherHeaders[key]}, {
  set() {}, status(code) { assert.fail("unexpected HTTP " + code); }, json(data) { accepted = data.id; },
});
await check(get(accepted), 200);
await assertPending(sibling, false);
await assertPending(failed, true);
assert.equal((await failed.job.get()).get("deleteAt").toMillis(), now + 60000);
await failed.job.update({deleteAt: new Date(Date.now() - 1)});
await Promise.all([create(owner, "first-recovery-upload"), create(other, "second-recovery-upload")]);
await assertPending(failed, false);
await check(get(accepted), 200);
console.log("Community media: access, retries, moderation, 24h expiry, dashboard removal and bounded orphan cleanup passed.");
await admin.app().delete();
