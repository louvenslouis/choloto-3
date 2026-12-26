import assert from "node:assert/strict";
import {createRequire} from "node:module";
import {randomUUID} from "node:crypto";

assert.equal(process.env.GCLOUD_PROJECT, "demo-choloto");
assert.ok(process.env.FIRESTORE_EMULATOR_HOST);
assert.ok(process.env.FIREBASE_AUTH_EMULATOR_HOST);
const require = createRequire(import.meta.url);
const admin = require("../functions/node_modules/firebase-admin");
const {createAppAudience} = require("../functions/app_audience");
const app = admin.initializeApp({projectId: "demo-choloto"});
const firestore = app.firestore();
let now = Date.parse("2026-03-07T23:40:00-05:00");
const {record, read} = createAppAudience({firestore, clock: () => now});
const asAdmin = {auth: {uid: "admin", token: {admin: true}}};
const session = (provider) => ({
  auth: {uid: "account", token: {firebase: {sign_in_provider: provider}}},
});
const member = session("google.com");
const anonymous = session("anonymous");
const first = {id: randomUUID(), guest: false};
const second = {id: randomUUID(), guest: true};
const load = (days) => read({days}, asAdmin);
try {
  for (const viewer of [
    {},
    member,
    anonymous,
    {auth: {uid: "x", token: {email: "sanonmaeva064@gmail.com"}}},
  ]) {
    await assert.rejects(read({days: 30}, viewer), {code: "permission-denied"});
  }
  for (const input of [{days: 31}, {recent: true, uid: "user"}, null]) {
    await assert.rejects(read(input, asAdmin), {code: "invalid-argument"});
  }
  assert.deepEqual(await load(30), {visitors: null});
  for (const data of [
    {...first, id: "bad/path"},
    {...first, uid: "guest"},
    {...first, guest: 1},
    {...first, signedIn: true},
  ]) {
    await assert.rejects(record(data, {}), {code: "invalid-argument"});
  }
  await Promise.all([record(first, {}), record(first, {})]);
  await record({...first, guest: true}, anonymous);
  await record(second, anonymous);
  const guests = await load(7);
  assert.equal(guests.visitors, 2);
  assert.equal(guests.signedIn, 0);
  assert.equal(guests.guests, 2);
  assert.equal(guests.sessions, 2);
  await record(first, member);
  await record(first, {});
  const mixed = await load(1);
  assert.equal(mixed.signedIn, 1);
  assert.equal(mixed.visitors, 2);
  assert.equal(mixed.guests, 2);
  assert.equal(mixed.sessions, 2);
  assert.equal(mixed.newUsers, 2);
  assert.equal(mixed.trend.signedIn[23], 1);
  assert.equal(mixed.trend.signedOut[23], 1);
  assert.equal((await read({recent: true}, asAdmin)).active, 2);
  const verifiedAdmin = {
    auth: {
      uid: "verified",
      token: {
        email: "sanonmaeva064@gmail.com",
        email_verified: true,
      },
    },
  };
  assert.deepEqual(await read({days: 1}, verifiedAdmin), mixed);
  assert.equal((await firestore.collection("user").get()).size, 0);
  const signup = await fetch(
    "http://" +
      process.env.FIREBASE_AUTH_EMULATOR_HOST +
      "/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key",
    {
      method: "POST",
      headers: {"content-type": "application/json"},
      body: JSON.stringify({
        email: "audience@example.test",
        password: "audience-test-only",
        returnSecureToken: true,
      }),
    },
  );
  assert.equal(signup.status, 200);
  const {idToken} = await signup.json();
  assert.ok(idToken);
  const docs = await firestore.collection("appAudience").get();
  assert.equal(docs.size, 2);
  for (const doc of docs.docs) {
    const encoded = JSON.stringify([doc.id, doc.data()]);
    for (const secret of ["account", first.id, second.id]) assert.ok(!encoded.includes(secret));
    assert.equal(doc.get("expiresAt").toMillis(), now + 90 * 86400000);
    const url =
      "http://" +
      process.env.FIRESTORE_EMULATOR_HOST +
      "/v1/projects/demo-choloto/databases/(default)/documents/" +
      doc.ref.path;
    for (const token of [null, idToken]) {
      const headers = {
        "content-type": "application/json",
        ...(token ? {authorization: "Bearer " + token} : {}),
      };
      assert.equal((await fetch(url, {headers})).status, 403);
      assert.equal(
        (await fetch(url, {headers, method: "PATCH", body: '{"fields":{}}'})).status,
        403,
      );
    }
  }
  now = Date.parse("2026-03-08T00:15:00-05:00");
  assert.equal((await read({recent: true}, asAdmin)).active, 0);
  await record(first, {});
  const today = await load(1);
  assert.equal(today.sessions, 1);
  assert.equal(today.signedIn, 0);
  assert.equal(today.newUsers, 0);
  assert.deepEqual(today.trend.signedOut, [1]);
  const week = await load(7);
  assert.equal(week.sessions, 3);
  assert.equal(week.visitors, 2);
  assert.equal(week.signedIn, 1);
  assert.deepEqual(week.trend, {start: "2026-03-07", signedIn: [1, 0], signedOut: [1, 1]});
  now = Date.parse("2026-03-09T01:05:00-04:00");
  await record(first, member);
  assert.deepEqual((await load(30)).trend.signedIn, [1, 0, 1]);
  now += 91 * 86400000;
  await record(first, member);
  const report = await load(90);
  assert.equal(report.visitors, 1);
  assert.equal(report.trend.signedIn.length, 90);
  assert.equal(report.sessions, 1);
  assert.equal(
    (await firestore.collection("appAudience").where("lastSeen", "==", now).get()).docs[0].get(
      "history",
    ).length,
    1,
  );
  console.log("Audience: guest, login, deduplication, privacy, limits and Haiti calendar passed.");
} finally {
  await app.delete();
}
