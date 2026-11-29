// Run under firebase emulators:exec --only functions,firestore,auth --project demo-choloto.
import assert from 'node:assert/strict';
import {randomBytes, randomUUID} from 'node:crypto';
import {createRequire} from 'node:module';

assert.equal(process.env.GCLOUD_PROJECT, 'demo-choloto');
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
assert.ok(authHost && firestoreHost, 'Local Auth and Firestore emulators required');
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST || '127.0.0.1:5001';
const url = `http://${functionsHost}/demo-choloto/northamerica-northeast1/communityStories`;
const require = createRequire(new URL('../functions/package.json', import.meta.url));
const admin = require('firebase-admin');
admin.initializeApp({projectId: 'demo-choloto'});
const db = admin.firestore();

async function call(data, token, error) {
  const response = await fetch(url, {
    method: 'POST',
    headers: {'content-type': 'application/json', ...(token ? {authorization: `Bearer ${token}`} : {})},
    body: JSON.stringify({data}),
  });
  const body = await response.json();
  if (error) {
    assert.equal(body.error?.status, error, JSON.stringify(body));
  } else {
    assert.equal(response.status, 200, JSON.stringify(body));
    return body.result;
  }
}

async function signUp(email) {
  const response = await fetch(`http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo`, {
    method: 'POST', headers: {'content-type': 'application/json'},
    body: JSON.stringify({...(email ? {email, password: 'test-password'} : {}), returnSecureToken: true}),
  });
  const body = await response.json();
  assert.equal(response.status, 200, JSON.stringify(body));
  return body.idToken;
}

const token = await signUp('member@community.test');
const other = await signUp('other@community.test');
const anonymousToken = await signUp();
const guestKey = randomBytes(32).toString('base64url');
const secondKey = randomBytes(32).toString('base64url');
assert.deepEqual((await call({action: 'list'})).posts, []);
const missing = 'f'.repeat(64);
await call({action: 'get', id: missing}, null, 'NOT_FOUND');
await call({action: 'comments', id: missing}, null, 'NOT_FOUND');
await call({action: 'report', id: missing, guestKey}, null, 'NOT_FOUND');
const publish = {action: 'publish', requestId: randomUUID(), text: '  Bon tirage  '};
await call(publish, null, 'UNAUTHENTICATED');
await call({...publish, guestKey: 'someone'}, null, 'INVALID_ARGUMENT');
await call({...publish, createdAt: Date.now()}, token, 'INVALID_ARGUMENT');
await call({...publish, author: 'pseudo'}, token, 'INVALID_ARGUMENT');
await call({...publish, text: ' '}, token, 'INVALID_ARGUMENT');
await call({...publish, text: 'a'.repeat(501)}, token, 'INVALID_ARGUMENT');
await call({action: 'list', cursor: 'not-a-cursor'}, token, 'INVALID_ARGUMENT');

await call({...publish, guestKey}, null, 'UNAUTHENTICATED');
await call(publish, anonymousToken, 'UNAUTHENTICATED');
await call({...publish, guestKey}, anonymousToken, 'UNAUTHENTICATED');
assert.deepEqual((await call({action: 'list'})).posts, []);
const {post} = await call(publish, token);
const {id} = post;
assert.equal(post.text, 'Bon tirage');
assert.equal(post.expiresAt - post.createdAt, 86400000);
assert.deepEqual(Object.keys(post).sort(),
  ['id', 'text', 'createdAt', 'expiresAt', 'likeCount', 'commentCount', 'liked'].sort());
assert.deepEqual((await call(publish, token)).post, post);
await call({...publish, text: 'other'}, token, 'INVALID_ARGUMENT');
const memberPost = (await call(publish, other)).post;
assert.notEqual(memberPost.id, id);
assert.deepEqual((await call({action: 'get', id})).post, post);
assert.deepEqual(new Set((await call({action: 'list'})).posts.map(item => item.id)), new Set([id, memberPost.id]));

const like = {action: 'like', id, liked: true};
await call(like, null, 'UNAUTHENTICATED');
await call({...like, liked: 1}, token, 'INVALID_ARGUMENT');
assert.equal((await call(like, anonymousToken)).post.liked, true);
assert.equal((await call({...like, liked: false}, anonymousToken)).post.likeCount, 0);
await Promise.all([call(like, token), call(like, token), call({...like, guestKey})]);
assert.equal((await call({action: 'get', id})).post.likeCount, 2);
assert.equal((await call({action: 'get', id, guestKey})).post.liked, true);
assert.equal((await call({action: 'get', id, guestKey: secondKey})).post.liked, false);
assert.equal((await call({action: 'get', id}, other)).post.liked, false);
assert.equal((await call({action: 'list'}, token)).posts.find(item => item.id === id).liked, true);
assert.equal((await call({...like, liked: false}, other)).post.likeCount, 2);
assert.equal((await call({...like, liked: false}, token)).post.likeCount, 1);

const send = {action: 'comment', id, text: 'Bien joué', requestId: randomUUID()};
await call(send, null, 'UNAUTHENTICATED');
await call({...send, guestKey}, null, 'UNAUTHENTICATED');
await call(send, anonymousToken, 'UNAUTHENTICATED');
assert.equal((await call({action: 'get', id})).post.commentCount, 0);
await call({...send, text: 'a'.repeat(301)}, token, 'INVALID_ARGUMENT');
assert.deepEqual((await call({action: 'comments', id})).comments, []);
const [first, retry] = await Promise.all([call(send, token), call(send, token)]);
assert.deepEqual(first.comment, retry.comment);
assert.equal(retry.post.commentCount, 1);
assert.deepEqual(Object.keys(first.comment).sort(), ['id', 'text', 'createdAt'].sort());
const response = await call(send, other);
assert.equal(response.post.commentCount, 2);
assert.deepEqual((await call({action: 'comments', id})).comments, [response.comment, first.comment]);
await call({...send, text: 'edited'}, token, 'INVALID_ARGUMENT');
const report = {action: 'report', id};
await call(report, null, 'UNAUTHENTICATED');
assert.deepEqual(await call({...report, guestKey}), {reported: true});
await call({...report, guestKey});
await call(report, other);
await call(report, anonymousToken);

const posts = db.collection('communityStories');
const ref = posts.doc(id);
assert.equal((await ref.get()).get('reportCount'), 3);
assert.equal((await ref.collection('reports').get()).size, 3);
assert.equal((await ref.collection('reactions').get()).size, 1);
assert.ok(!Object.hasOwn((await call({action: 'get', id})).post, 'reportCount'));

// Equal timestamps across page boundaries and the exact 24h cut-off.
const timestamp = Date.now() - 10000;
const batch = db.batch();
for (let i = 0; i < 31; i++) {
  const otherId = i.toString(16).padStart(64, '0');
  batch.set(posts.doc(otherId), {text: 'test', createdAt: timestamp, expiresAt: timestamp + 86400000,
    likeCount: 0, commentCount: 0});
  batch.set(ref.collection('comments').doc(otherId), {text: 'test', createdAt: timestamp});
}
await batch.commit();
for (const [action, key] of [['list', 'posts'], ['comments', 'comments']]) {
  const query = {action, ...(action === 'comments' ? {id} : {})};
  const page = await call(query);
  assert.equal(page[key].length, 30);
  assert.ok(page.nextCursor);
  const next = await call({...query, cursor: page.nextCursor});
  assert.equal(next.nextCursor, null);
  assert.equal(next[key].length, 3);
  assert.equal(new Set([...page[key], ...next[key]].map(item => item.id)).size, 33);
}

const expiresAt = Date.now();
await ref.update({createdAt: expiresAt - 86400000, expiresAt});
assert.ok(!(await call({action: 'list'})).posts.some(item => item.id === id));
for (const request of [{action: 'get', id}, {action: 'comments', id}, like, send, report, publish]) {
  await call(request, token, 'NOT_FOUND');
}
assert.equal((await ref.get()).get('commentCount'), 2);
assert.equal((await ref.get()).get('reportCount'), 3);
await admin.app().delete();
console.log('Community callable integration checks passed.');
