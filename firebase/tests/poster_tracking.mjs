import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {createHash, randomUUID} from 'node:crypto';

assert.equal(process.env.GCLOUD_PROJECT, 'demo-choloto');
assert.ok(process.env.FIRESTORE_EMULATOR_HOST);
const require = createRequire(import.meta.url);
const admin = require('../functions/node_modules/firebase-admin');
const {createPosterTracking} = require('../functions/poster_tracking');
const app = admin.initializeApp({projectId: 'demo-choloto'});
const firestore = app.firestore();
const track = createPosterTracking({firestore});
const member = uid => ({auth: {uid, token: {firebase: {sign_in_provider: 'google.com'}}}});
const guest = {auth: {uid: 'anonymous', token: {firebase: {sign_in_provider: 'anonymous'}}}};
const shareId = randomUUID();
const link = {action: 'register', source: 'bingo', shareId, visitorId: randomUUID()};
const click = {action: 'open', shareId, visitId: randomUUID(), visitorId: randomUUID()};
const claim = {...click, action: 'claim'};
const visits = () => firestore.collection('posterVisits').where('share_id', '==', shareId).get();

try {
  await assert.rejects(track(click, {}), {code: 'not-found'});
  for (const bad of [{source: 'community'}, {shareId: 'bad/path'}, {visitorId: ''}, {action: 'payment'}]) {
    await assert.rejects(track({...link, ...bad}, {}), {code: 'invalid-argument'});
  }
  await track(link, member('author'));
  await track({...link, source: 'croix'}, member('someone-else'));
  const stored = (await firestore.doc('posterShares/' + shareId).get()).data();
  assert.equal(stored.author_uid, 'author');
  assert.equal(stored.source, 'bingo');
  assert.notEqual(stored.author_hash, link.visitorId);
  await track({...click, visitorId: link.visitorId}, {});
  const authorDevice = {...click, visitorId: randomUUID()};
  await track(authorDevice, member('author'));
  await track({...authorDevice, visitId: randomUUID()}, {});
  await track(claim, member('reader'));
  assert.equal((await visits()).size, 0);
  await Promise.all([track({...click, user_uid: 'forged', source: 'croix'}, guest), track(click, {})]);
  const opened = await visits();
  assert.equal(opened.size, 1);
  const doc = opened.docs[0];
  assert.notEqual(doc.id, click.visitId);
  assert.notEqual(doc.data().visitor_hash, click.visitorId);
  assert.equal(doc.data().source, 'bingo');
  assert.equal(doc.data().user_uid, undefined);
  for (const session of [{}, guest]) await assert.rejects(track(claim, session), {code: 'unauthenticated'});
  await assert.rejects(track({...claim, visitorId: randomUUID()}, member('other')), {code: 'permission-denied'});
  await track(claim, member('reader'));
  await track(claim, member('other'));
  await track(click, member('other'));
  const bound = (await doc.ref.get()).data();
  assert.equal(bound.user_uid, 'reader');
  assert.ok(bound.opened_at.isEqual(doc.data().opened_at));
  assert.ok(bound.bound_at.toMillis() >= bound.opened_at.toMillis());
  const other = {...click, visitId: randomUUID()};
  await track(other, {});
  await track({...other, action: 'claim'}, member('author'));
  assert.equal((await visits()).docs.filter(d => d.data().self).length, 1);
  const old = {...click, visitorId: randomUUID(), visitId: randomUUID()};
  await track(old, {});
  const expired = (await visits()).docs.find(d => !d.data().self && !d.data().user_uid);
  await expired.ref.update({opened_at: new Date(Date.now() - 31 * 86400000)});
  await track({...old, action: 'claim'}, member('late'));
  assert.equal((await expired.ref.get()).data().user_uid, undefined);
  const cross = {...link, shareId: randomUUID(), source: 'croix'};
  await track(cross, {});
  await track({...click, shareId: cross.shareId, visitId: randomUUID()}, member('reader'));
  const direct = (await firestore.collection('posterVisits').where('share_id', '==', cross.shareId).get()).docs[0].data();
  assert.equal(direct.source, 'croix');
  assert.equal(direct.user_uid, 'reader');
  assert.ok(direct.bound_at.isEqual(direct.opened_at));
  console.log('Poster registration, guest, binding, replay, expiry and self-open checks passed.');

  // Same public URLs as the Flutter client. A new device can reuse the
  // account's link, but another account cannot take it or claim the sends.
  const fixed = {...link, shareId: 'p1_7adf7e8134eeabdcb56a74a0da0b7838', requestId: randomUUID(),
    publicationId: 'post-1', ticket: '2'};
  const sender = member('sender');
  await assert.rejects(track(fixed, member('someone-else')), {code: 'permission-denied'});
  await assert.rejects(track(fixed, guest), {code: 'permission-denied'});
  await assert.rejects(track({...fixed, source: 'other'}, sender), {code: 'invalid-argument'});
  await track(fixed, sender);
  const firstSend = await firestore.doc('posterShares/send_' + fixed.requestId).get();
  const targetId = firstSend.get('share_id');
  const directory = firestore.doc('posterLinks/' + targetId);
  const original = (await directory.get()).data();
  await track(fixed, sender);
  const deviceTwo = {...fixed, visitorId: randomUUID(), requestId: randomUUID()};
  await track(deviceTwo, sender);
  assert.deepEqual((await directory.get()).data(), original);
  assert.equal(original.author_uid, 'sender');
  const sends = await firestore.collection('posterShares').where('share_id', '==', targetId).get();
  assert.equal(sends.size, 2);
  assert.ok(sends.docs.every(d => d.data().link_created_at.isEqual(original.created_at)));
  const readerOpen = {...fixed, ...click, shareId: fixed.shareId, visitId: randomUUID()};
  await assert.rejects(track({...readerOpen, ticket: '1'}, {}), {code: 'not-found'});
  await track({...readerOpen, visitorId: deviceTwo.visitorId}, sender);
  const openFrom = (id, session = {}) =>
    track({...readerOpen, visitorId: id, visitId: randomUUID()}, session);
  await openFrom(deviceTwo.visitorId);
  await openFrom(deviceTwo.visitorId, guest);
  await openFrom(deviceTwo.visitorId, member('second-account'));
  const targetVisits = () => firestore.collection('posterVisits').where('share_id', '==', targetId).get();
  assert.equal((await targetVisits()).size, 0, 'second sending device is excluded after logout');

  const device = {action: 'device', visitorId: randomUUID()};
  for (const session of [{}, guest]) {
    await assert.rejects(track(device, session), {code: 'unauthenticated'});
  }
  await assert.rejects(track({...device, visitorId: 'bad'}, sender), {code: 'invalid-argument'});
  await assert.rejects(track({...device, uid: 'anyone'}, sender), {code: 'invalid-argument'});
  await Promise.all([track(device, sender), track(device, sender)]);
  await openFrom(device.visitorId);
  assert.equal((await targetVisits()).size, 0, 'login alone protects the installation');
  const restored = randomUUID();
  const pending = {...readerOpen, visitorId: restored, visitId: randomUUID()};
  await track(pending, {});
  await track({...pending, action: 'claim'}, sender);
  await openFrom(restored);
  const pendingRows = await targetVisits();
  assert.equal(pendingRows.size, 1);
  assert.equal(pendingRows.docs[0].get('self'), true);
  await track({action:'device', visitorId:readerOpen.visitorId},member('customer'));
  await track(readerOpen, member('customer'));
  const readers = (await targetVisits()).docs.filter(doc => !doc.get('self'));
  assert.equal(readers.length, 1);
  assert.equal(readers[0].get('author_uid'), 'sender');
  assert.equal(readers[0].get('user_uid'), 'customer');
  for (const source of ['bingo','croix','community','draw']) {
    const event = {...fixed, source, ticket: '0', requestId: randomUUID()};
    await track(event, sender);
    await track({...readerOpen, source, ticket: '0', visitorId: deviceTwo.visitorId, visitId: randomUUID()}, {});
    await track({...readerOpen, source, ticket: '0', visitId: randomUUID()}, {});
  }
  const content = await firestore.collection('posterVisits').where('referral', '==', fixed.shareId).get();
  assert.equal(new Set(content.docs.map(d => d.get('share_id'))).size, 5);
  assert.equal(content.docs.filter(doc => !doc.get('self')).length, 5);
  const guestId = 'p1_' + createHash('sha256').update(JSON.stringify(
    ['choloto-poster-v1', 'guest', link.visitorId])).digest('hex').slice(0, 32);
  const guestSend = {...link, source: 'croix', shareId: guestId, requestId: randomUUID()};
  await track(guestSend, guest);
  await assert.rejects(track({...guestSend, visitorId: randomUUID()}, {}), {code: 'permission-denied'});
  console.log('Permanent member and guest codes across all destinations passed.');

  const hub = await fetch(`http://${process.env.FIREBASE_EMULATOR_HUB}/emulators`);
  const {functions} = await hub.json();
  assert.ok(functions, 'Run with the Functions, Auth and Firestore emulators');
  const endpoint = `http://${functions.host}:${functions.port}/demo-choloto/northamerica-northeast1/posterTracking`;
  const send = async (data, token) => {
    const response = await fetch(endpoint, {
      method: 'POST',
      headers: {'content-type': 'application/json', ...(token && {authorization: 'Bearer ' + token})},
      body: JSON.stringify({data}),
    });
    const body = await response.json();
    assert.equal(response.status, 200, JSON.stringify(body));
    assert.deepEqual(body.result, {ok: true});
  };
  const publicLink = {...link, shareId: randomUUID()};
  const landing = {...click, shareId: publicLink.shareId, visitId: randomUUID()};
  await send(publicLink);
  await send(landing);
  const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
  assert.ok(authHost);
  const signup = await fetch(`http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake`, {
    method: 'POST', headers: {'content-type': 'application/json'},
    body: JSON.stringify({email: 'poster-reader@example.test', password: 'test-password', returnSecureToken: true}),
  });
  const {idToken, localId} = await signup.json();
  assert.ok(localId);
  const known = {action: 'device', visitorId: randomUUID()};
  await send(known, idToken);
  const memberLink = {...link, shareId: randomUUID(),visitorId: randomUUID()};
  await send(memberLink, idToken);
  await send({...click, shareId: memberLink.shareId, visitorId: known.visitorId, visitId: randomUUID()});
  const selfOpens = await firestore.collection('posterVisits').where('share_id', '==', memberLink.shareId).get();
  assert.equal(selfOpens.size, 0);
  await send({...landing, action: 'claim', user_uid: 'spoofed'}, idToken);
  const claimed = await firestore.collection('posterVisits').where('share_id', '==', publicLink.shareId).get();
  assert.equal(claimed.size, 1);
  assert.equal(claimed.docs[0].data().user_uid, localId);
  console.log('Local callable: registered link, guest landing, signup and authenticated claim passed.');
} finally {
  await app.delete();
}
