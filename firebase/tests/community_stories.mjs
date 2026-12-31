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

async function call(data, token, error, endpoint = url) {
  const response = await fetch(endpoint, {
    method: 'POST',
    headers: {'content-type': 'application/json', ...(token ? {authorization: `Bearer ${token}`} : {})},
    body: JSON.stringify({data}),
  });
  const body = await response.json();
  if (error) {
    assert.equal(body.error?.status, error, JSON.stringify(body));
    return body.error;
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
  ['id', 'text', 'createdAt', 'expiresAt', 'likeCount', 'commentCount', 'liked', 'isMine'].sort());
assert.deepEqual((await call(publish, token)).post, post);
await call({...publish, text: 'other'}, token, 'INVALID_ARGUMENT');
const memberPost = (await call(publish, other)).post;
assert.notEqual(memberPost.id, id);
const {isMine, ...anonymousPost} = post;
assert.equal(isMine, true);
assert.deepEqual((await call({action: 'get', id})).post, anonymousPost);
assert.deepEqual((await call({action: 'get', id}, other)).post, anonymousPost);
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
// The split admin callable uses the same project, but requires verified admin credentials.
const adminUrl = url.replace(/communityStories$/, 'communityModeration');
const mod = (data, jwt, error) => call(data, jwt, error, adminUrl);
for (const jwt of [undefined, anonymousToken, other]) {
  for (const action of ['posts', 'comments', 'remove', 'suspend', 'lift', 'resolve', 'suspensions', 'purgeExpired']) {
    await mod({action, id: memberPost.id}, jwt, 'PERMISSION_DENIED');
  }
}
const moderatorEmail = 'moderator@community.test';
await signUp(moderatorEmail);
const moderator = await admin.auth().getUserByEmail(moderatorEmail);
await admin.auth().setCustomUserClaims(moderator.uid, {admin: true});
async function signIn(email) {
  const login = await fetch(`http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo`, {
    method: 'POST', headers: {'content-type': 'application/json'},
    body: JSON.stringify({email, password: 'test-password', returnSecureToken: true}),
  });
  assert.equal(login.status, 200);
  return (await login.json()).idToken;
}
const modToken = await signIn(moderatorEmail);
// The historical email allowlist requires a verified address for moderation.
const legacyAdminEmail = 'sanonmaeva064@gmail.com';
const unverifiedAdmin = await signUp(legacyAdminEmail);
await mod({action: 'posts'}, unverifiedAdmin, 'PERMISSION_DENIED');
const legacyAdmin = await admin.auth().getUserByEmail(legacyAdminEmail);
await admin.auth().updateUser(legacyAdmin.uid, {emailVerified: true});
assert.ok((await mod({action: 'posts'}, await signIn(legacyAdminEmail))).items.length);
// Once the 24 hours elapse, the report queue and administrative API must
// also stop revealing the content, even before an administrator opens the dashboard.
assert.ok(!(await mod({action: 'posts', reported: true}, modToken)).items.some(item => item.id === id));
await mod({action: 'comments', id}, modToken, 'NOT_FOUND');
await mod({action: 'suspend', id, days: 2}, modToken, 'NOT_FOUND');
const activeId = memberPost.id;
const edit = {action: 'edit', id: activeId, text: 'Updated', previousText: memberPost.text};
for (const action of [edit, {action: 'delete', id: activeId}]) {
  await call({...action, guestKey}, null, 'UNAUTHENTICATED');
  await call(action, anonymousToken, 'UNAUTHENTICATED');
  await call(action, token, 'PERMISSION_DENIED');
}
const changed = (await call(edit, other)).post;
assert.equal(changed.text, 'Updated');
assert.equal(changed.expiresAt, memberPost.expiresAt);
assert.equal(changed.isMine, true);
assert.equal((await call(publish, other)).post.text, changed.text);
await call({...publish, text: changed.text}, other, 'INVALID_ARGUMENT');
await call({...edit, text: 'Stale change'}, other, 'ABORTED');
assert.equal((await call({action: 'get', id: activeId})).post.text, 'Updated');
await call({action: 'report', id: activeId, guestKey});
assert.ok((await mod({action: 'posts', reported: true}, modToken)).items.some(p => p.id === activeId && p.reportCount === 1));
await mod({action: 'resolve', id: activeId, reportVersion: 2}, modToken, 'ABORTED');
await mod({action: 'resolve', id: activeId, reportVersion: 1}, modToken);
assert.ok(!(await mod({action: 'posts', reported: true}, modToken)).items.some(p => p.id === activeId));

const newComment = {...send, id: activeId, requestId: randomUUID()};
const {comment: ownComment} = await call(newComment, token);
const target = {id: activeId, commentId: ownComment.id};
const authorRef = (await mod({action: 'comments', id: activeId}, modToken)).items[0].authorRef;
assert.match(authorRef, /^[a-f0-9]{8}$/);
await mod({...target, action: 'suspend', days: 0.5}, modToken, 'INVALID_ARGUMENT');
await mod({...target, action: 'suspend', days: 3}, modToken);
const [ban] = (await mod({action: 'suspensions'}, modToken)).items;
assert.equal(ban.id.slice(0, 8), authorRef);
assert.equal(ban.until - ban.startedAt, 3 * 86400000);
const deniedWrite = await call({...publish, requestId: randomUUID()}, token, 'PERMISSION_DENIED');
assert.equal(deniedWrite.details.suspendedUntil, ban.until);
await call({...newComment, requestId: randomUUID()}, token, 'PERMISSION_DENIED');
await call({action: 'like', id: activeId, liked: true}, token);
await call({action: 'report', id: activeId}, token);
// A new report after dismissal can have the same pending count as the first.
await mod({action: 'resolve', id: activeId, reportVersion: 1}, modToken, 'ABORTED');
await mod({action: 'resolve', id: activeId, reportVersion: 2}, modToken);
await mod({action: 'lift', id: ban.id, until: 0}, modToken, 'ABORTED');
await mod({action: 'lift', id: ban.id, until: ban.until}, modToken);
await call({...publish, requestId: randomUUID()}, token);
for (let i = 0; i < 2; i++) await mod({...target, action: 'remove'}, modToken);
assert.equal((await call({action: 'get', id: activeId})).post.commentCount, 0);
assert.deepEqual((await call({action: 'comments', id: activeId})).comments, []);
await call(newComment, token, 'NOT_FOUND');

await mod({action: 'suspend', id: activeId, days: 2}, modToken);
await call({...edit, previousText: changed.text}, other, 'PERMISSION_DENIED');
await call({action: 'delete', id: activeId}, other);
await call({action: 'get', id: activeId}, null, 'NOT_FOUND');
await call({action: 'delete', id: activeId}, other);
const [otherBan] = (await mod({action: 'suspensions'}, modToken)).items;
await db.collection('communitySuspensions').doc(otherBan.id).update({until: Date.now() - 1});
assert.deepEqual((await mod({action: 'suspensions'}, modToken)).items, []);
await call(publish, other, 'NOT_FOUND'); // The original request cannot restore deleted content.
const fresh = (await call({...publish, requestId: randomUUID()}, other)).post;
await mod({action: 'remove', id: fresh.id}, modToken);
await call({action: 'get', id: fresh.id}, null, 'NOT_FOUND');
const legacyId = '0'.repeat(64);
await call({action: 'delete', id: legacyId}, token, 'PERMISSION_DENIED');
await mod({action: 'suspend', id: legacyId, days: 1}, modToken, 'FAILED_PRECONDITION');
await mod({action: 'remove', id: legacyId}, modToken);
await call({action: 'get', id: legacyId}, null, 'NOT_FOUND');
// Drive successive batches as the dashboard does, with a fixed clock for the exact expiry boundary.
const {purgeExpiredBatch, statisticsRef} = require('./community_retention');
const cutoff = Date.now();
async function sweep() {
  let page;
  do { page = await purgeExpiredBatch(db, cutoff); } while (page.hasMore);
}
const edge = posts.doc('e'.repeat(64));
const live = posts.doc('d'.repeat(64));
const oldMarker = posts.doc('c'.repeat(64));
const historic = {text: 'Old format', likeCount: 0, commentCount: 0};
await edge.set({...historic, createdAt: cutoff - 86400000, expiresAt: cutoff});
await live.set({...historic, createdAt: cutoff - 86400000 + 1, expiresAt: cutoff + 1});
await oldMarker.set({removedAt: cutoff - 1000, ownerKey: 'private-author'});
await oldMarker.collection('comments').doc('private-comment').set({text: 'Removed content'});
const deep = ref.collection('comments').doc('0'.repeat(64)).collection('attachments').doc('private');
await deep.set({text: 'Nested content'});
// More than one worker page, including a large backlog with the same deadline.
const overdue = Array.from({length: 10}, (_, i) => posts.doc((100 + i).toString(16).padStart(64, '0')));
await Promise.all(overdue.map(item => item.set({...historic, createdAt: cutoff - 86400000, expiresAt: cutoff})));
const realDelete = db.recursiveDelete.bind(db);
db.recursiveDelete = async (collection) => {
  if (collection.path === ref.collection('reports').path) throw new Error('interrupted cleanup');
  return realDelete(collection);
};
await assert.rejects(sweep(), /interrupted cleanup/);
db.recursiveDelete = realDelete;
assert.deepEqual(Object.keys((await ref.get()).data()), ['removedAt']);
assert.equal((await ref.collection('reports').get()).size, 3);
const frozen = {publicationDay: new Date(expiresAt - 86400000).toISOString().slice(0, 10),
  publications: 1, likes: 1, comments: 33, reports: 3};
assert.deepEqual((await statisticsRef(ref).get()).data(), frozen);
await Promise.all([sweep(), sweep()]);
assert.deepEqual((await statisticsRef(ref).get()).data(), frozen);
assert.equal((await deep.get()).exists, false);
for (const purged of [ref, edge, oldMarker, posts.doc(activeId), posts.doc(fresh.id), ...overdue]) {
  assert.equal((await purged.get()).exists, false);
  assert.deepEqual(await purged.listCollections(), []);
  assert.equal((await statisticsRef(purged).get()).get('publications'), 1);
}
assert.deepEqual((await statisticsRef(oldMarker).get()).data(), {publications: 1, likes: 0, comments: 1, reports: 0});
assert.deepEqual((await statisticsRef(posts.doc(activeId)).get()).data(), {
  publicationDay: new Date(memberPost.createdAt).toISOString().slice(0, 10),
  publications: 1, likes: 1, comments: 1, reports: 2,
});
assert.equal((await live.get()).get('text'), historic.text);
assert.equal((await statisticsRef(live).get()).exists, false);
for (const action of [{action: 'get', id}, {action: 'comments', id}, like, send, report, publish]) {
  await call(action, token, 'NOT_FOUND');
}
await call(publish, other, 'NOT_FOUND');
await call({...publish, requestId: randomUUID()}, other);
// Exercise the public moderation API used at dashboard startup, including
// a backlog larger than one batch. These reads alone never trigger deletion.
await mod({action: 'posts'}, modToken);
assert.equal((await live.get()).exists, true);
await mod({action: 'purgeExpired', cutoff: Date.now() + 86400000}, modToken, 'INVALID_ARGUMENT');
await Promise.all(overdue.map(item => posts.doc('f' + item.id.slice(1)).set({
  ...historic, createdAt: cutoff - 86400000, expiresAt: cutoff,
})));
assert.deepEqual(await mod({action: 'purgeExpired'}, modToken), {hasMore: true});
const tabs = await Promise.all([mod({action: 'purgeExpired'}, modToken), mod({action: 'purgeExpired'}, modToken)]);
assert.deepEqual(tabs, [{hasMore: false}, {hasMore: false}]);
assert.deepEqual(await mod({action: 'purgeExpired'}, modToken), {hasMore: false});
assert.equal((await live.get()).exists, false);
assert.equal((await statisticsRef(live).get()).get('publications'), 1);
console.log('Community retention, recursive deletion and anonymous statistics checks passed.');

// Only distinct, unresolved member reports on this story can suspend its author.
const reporters = await Promise.all(Array.from({length: 7}, (_, i) => signUp(`reporter${i}@community.test`)));
const companion = (await call({...publish, requestId: randomUUID(), text: 'Other status'}, other)).post;
const unrelated = (await call({...publish, requestId: randomUUID()}, token)).post;
const existingComment = (await call({...send, id: companion.id}, token)).comment;
const before = (await call({...like, id: companion.id}, token)).post;
const memberUid = (await admin.auth().getUserByEmail('member@community.test')).uid;
const directBan = db.doc('communityBans/' + memberUid);
await directBan.set({until: new Date(Date.now() + 86400000), appliedBy: 'automatic'});
await call({...publish, requestId: randomUUID()}, token, 'PERMISSION_DENIED');
await call({...send, id: companion.id, requestId: randomUUID()}, token, 'PERMISSION_DENIED');
assert.deepEqual((await call({action: 'get', id: companion.id}, token)).post, before);
await directBan.delete();
const autoPost = (await call({...publish, requestId: randomUUID()}, other)).post;
const flag = {action: 'report', id: autoPost.id};
const suspensions = async () => (await mod({action: 'suspensions'}, modToken)).items;
await call({...flag, guestKey});
await call(flag, anonymousToken);
await call(flag, other); // Author.
await Promise.all([call(flag, token), call(flag, token)]);
await call(flag, reporters[0]);
assert.deepEqual(await suspensions(), []);
await mod({action: 'resolve', id: flag.id, reportVersion: 5}, modToken);
await call(flag, token); // A retry after resolution must not re-open the report.
await call({...flag, guestKey: secondKey});
await call(flag, reporters[1]);
await call(flag, reporters[2]);
assert.deepEqual(await suspensions(), []);
await Promise.all([call(flag, reporters[3]), call(flag, reporters[3])]);
const [automatic] = await suspensions();
assert.ok(automatic);
assert.equal(automatic.id, (await posts.doc(flag.id).get()).get('ownerKey'));
assert.equal(automatic.until - automatic.startedAt, 86400000);
const denied = await call({...newComment, id: flag.id}, other, 'PERMISSION_DENIED');
assert.equal(denied.details.suspendedUntil, automatic.until);
assert.deepEqual((await call({action: 'get', id: flag.id}, other)).post, autoPost);
const affected = [flag.id, companion.id];
for (const reader of [undefined, anonymousToken, token]) {
  const feed = (await call({action: 'list'}, reader)).posts;
  assert.ok(feed.some((item) => item.id === unrelated.id));
  for (const id of affected) {
    assert.ok(!feed.some((item) => item.id === id));
    await call({action: 'get', id}, reader, 'NOT_FOUND');
    await call({action: 'comments', id}, reader, 'NOT_FOUND');
  }
}
await call({...like, id: companion.id, guestKey}, null, 'NOT_FOUND');
await call({...send, id: companion.id, requestId: randomUUID()}, token, 'NOT_FOUND');
await call({action: 'report', id: companion.id}, token, 'NOT_FOUND');
const ownFeed = (await call({action: 'list'}, other)).posts;
const queue = (await mod({action: 'posts'}, modToken)).items;
for (const id of affected) {
  assert.ok(ownFeed.some((item) => item.id === id && item.isMine));
  assert.ok(queue.some((item) => item.id === id));
}
assert.equal((await mod({action: 'comments', id: companion.id}, modToken)).items[0].id, existingComment.id);
await mod({action: 'lift', id: automatic.id, until: automatic.until}, modToken);
assert.deepEqual((await call({action: 'get', id: companion.id}, token)).post, before);
assert.deepEqual((await call({action: 'comments', id: companion.id})).comments, [existingComment]);
const restored = (await call({action: 'list', guestKey})).posts;
assert.ok(affected.every((id) => restored.some((item) => item.id === id)));
await mod({action: 'resolve', id: flag.id, reportVersion: 9}, modToken);
for (const reporter of reporters.slice(4)) await call(flag, reporter);
assert.deepEqual(await suspensions(), []);

// Manual suspensions hide the same author's posts without altering the ban.
const manualPost = (await call({...publish, requestId: randomUUID()}, other)).post;
await mod({action: 'suspend', id: manualPost.id, days: 3}, modToken);
const [manual] = await suspensions();
for (const reporter of reporters.slice(0, 3)) await call({action: 'report', id: manualPost.id}, reporter, 'NOT_FOUND');
assert.deepEqual(await suspensions(), [manual]);
await call({action: 'get', id: companion.id}, token, 'NOT_FOUND');
await call({action: 'delete', id: companion.id}, other);

// A whole page of hidden stories must not prevent access to later results.
const fixtures = db.batch();
const sameTime = Date.now();
const visibleIds = [];
for (let i = 0; i < 32; i++) {
  const suffix = i.toString(16).padStart(63, '0');
  const post = {...historic, createdAt: sameTime, expiresAt: sameTime + 86400000};
  fixtures.set(posts.doc('9' + suffix), {...post, ownerKey: manual.id});
  fixtures.set(posts.doc('8' + suffix), post);
  visibleIds.unshift('8' + suffix);
}
await fixtures.commit();
const firstPage = await call({action: 'list', guestKey});
assert.deepEqual(firstPage.posts.map((item) => item.id), visibleIds.slice(0, 30));
assert.equal(firstPage.nextCursor, `${sameTime}.${visibleIds[29]}`);
const secondPage = await call({action: 'list', guestKey, cursor: firstPage.nextCursor});
assert.deepEqual(secondPage.posts.slice(0, 2).map((item) => item.id), visibleIds.slice(30));
const expiredId = '9' + '0'.repeat(63);
await posts.doc(expiredId).update({createdAt: Date.now() - 86400000, expiresAt: Date.now()});
await mod({action: 'lift', id: manual.id, until: manual.until}, modToken);
await call({action: 'get', id: companion.id}, other, 'NOT_FOUND');
await call({action: 'get', id: expiredId}, token, 'NOT_FOUND');
assert.equal((await call({action: 'get', id: manualPost.id})).post.text, manualPost.text);
await call({action: 'report', id: manualPost.id}, reporters[3]);
assert.deepEqual(await suspensions(), []);

const unknown = posts.doc('b'.repeat(64));
await unknown.set({...historic, createdAt: Date.now(), expiresAt: Date.now() + 86400000});
for (const reporter of reporters.slice(0, 3)) await call({action: 'report', id: unknown.id}, reporter);
assert.equal((await unknown.get()).get('reportCount'), 3);
assert.deepEqual(await suspensions(), []);
console.log('Community automatic suspension and moderator override checks passed.');
await admin.app().delete();
console.log('Community callable integration checks passed.');
