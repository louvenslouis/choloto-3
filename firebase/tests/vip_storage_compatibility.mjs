// Run only against the local emulators with the dedicated demo project.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
const project = process.env.GCLOUD_PROJECT;
assert.equal(project, 'demo-choloto');
function local(key) {
  const host = process.env[key];
  assert.match(host, /^(127\.0\.0\.1|localhost):\d+$/);
  return 'http://' + host;
}
const storage =
  local('FIREBASE_STORAGE_EMULATOR_HOST') + '/v0/b/' + project + '.firebasestorage.app/o';
const auth = local('FIREBASE_AUTH_EMULATOR_HOST');
const db =
  local('FIRESTORE_EMULATOR_HOST') + '/v1/projects/' + project + '/databases/(default)/documents';
async function user(email) {
  const res = await fetch(auth + '/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'emulator-password', returnSecureToken: true }),
  });
  assert.equal(res.status, 200);
  return res.json();
}
const admin = await user('sanonmaeva064@gmail.com');
const vip = await user('vip@example.test');
const other = await user('expired@example.test');
const missing = await user('missing@example.test');
const id = 'evening';
const path = 'vipAudio/' + id + '/clip-1.mp3';
const headers = (actor) => (actor ? { Authorization: 'Firebase ' + actor.idToken } : {});
async function put(actor, key = path, type = 'audio/mpeg', body = Buffer.from([1, 2, 3, 4])) {
  // Match the Firebase web SDK's uploadBytes multipart request.
  const metadata = JSON.stringify({
    name: key,
    contentType: type,
    cacheControl: 'private,no-store',
  });
  const boundary = 'demo-choloto-mp3';
  return fetch(storage + '?name=' + encodeURIComponent(key), {
    method: 'POST',
    headers: {
      ...headers(actor),
      'Content-Type': 'multipart/related; boundary=' + boundary,
      'X-Goog-Upload-Protocol': 'multipart',
    },
    body: Buffer.concat([
      Buffer.from(
        '--' +
          boundary +
          '\r\nContent-Type: application/json; charset=utf-8\r\n\r\n' +
          metadata +
          '\r\n--' +
          boundary +
          '\r\nContent-Type: ' +
          type +
          '\r\n\r\n',
      ),
      body,
      Buffer.from('\r\n--' + boundary + '--'),
    ]),
  });
}
const get = (actor, key = path) =>
  fetch(storage + '/' + encodeURIComponent(key) + '?alt=media', { headers: headers(actor) });
const remove = (actor, key = path) =>
  fetch(storage + '/' + encodeURIComponent(key), { method: 'DELETE', headers: headers(actor) });
async function status(result, expected, label) {
  const r = await result;
  if (![expected].flat().includes(r.status))
    assert.fail(label + ' ' + r.status + ' ' + (await r.text()).slice(0, 500));
  return r;
}
async function profile(actor, expiry) {
  const url = db + '/user/' + actor.localId;
  const h = { Authorization: 'Bearer ' + actor.idToken, 'Content-Type': 'application/json' };
  await status(fetch(url, { headers: h }), 404, 'first lookup');
  await status(
    fetch(url, {
      method: 'PATCH',
      headers: h,
      body: JSON.stringify({ fields: { device: { stringValue: 'Android' } } }),
    }),
    200,
    'uid-less create',
  );
  await status(
    fetch(url + '?updateMask.fieldPaths=end_sub', {
      method: 'PATCH',
      headers: {
        ...h,
        Authorization: 'Bearer ' + admin.idToken,
      },
      body: JSON.stringify({ fields: { end_sub: { timestampValue: expiry } } }),
    }),
    200,
    'subscription',
  );
}
await profile(vip, '2099-01-01T00:00:00Z');
await profile(other, '2020-01-01T00:00:00Z');
const deny = [401, 403];
await status(put(null), deny, 'public upload');
await status(put(vip), deny, 'member upload');
await status(put(admin, path, 'text/plain'), deny, 'content type');
await status(put(admin, 'vipAudio/evening/test.txt'), deny, 'extension');
await status(put(admin, path, 'audio/mpeg', Buffer.alloc(950001)), deny, 'file limit');
const bytes = process.env.VIP_TEST_MP3
  ? await readFile(process.env.VIP_TEST_MP3)
  : Buffer.from([255, 243, 84, 0]);
await status(put(admin, path, 'audio/mpeg', bytes), 200, 'publisher upload');
await status(put(admin), deny, 'immutable path');
await status(get(null), deny, 'public download');
await status(get(vip), deny, 'unpublished clip');
await status(get(admin), 200, 'publisher preview');
console.log('Storage upload and private preview passed.');
const parent = 'projects/' + project + '/databases/(default)/documents/prediction/' + id;
const child = parent + '/vipAudio/voice';
const commit = (writes) =>
  fetch(db + ':commit', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + admin.idToken, 'Content-Type': 'application/json' },
    body: JSON.stringify({ writes }),
  });
const fields = { created_by: { stringValue: admin.localId }, periode: { stringValue: 'soir' } };
const publish = (revision) =>
  commit([
    {
      update: {
        name: parent,
        fields: {
          ...fields,
          vip_audio: {
            mapValue: {
              fields: {
                id: { stringValue: revision },
                duration_ms: { integerValue: '2000' },
                wave: { stringValue: 'QUJD' },
              },
            },
          },
        },
      },
      updateTransforms: [{ fieldPath: 'date', setToServerValue: 'REQUEST_TIME' }],
    },
    {
      update: {
        name: child,
        fields: {
          id: { stringValue: revision },
          path: { stringValue: 'vipAudio/' + id + '/' + revision + '.mp3' },
          cues: { mapValue: { fields: { favori: { integerValue: '0' } } } },
        },
      },
    },
  ]);
await status(publish('clip-1'), 200, 'link uploaded MP3');
await status(get(null), deny, 'public linked clip');
await status(get(other), deny, 'expired');
await status(get(missing), deny, 'missing profile');
await status(fetch(storage + '?prefix=vipAudio%2F', { headers: headers(vip) }), deny, 'no listing');
const response = await status(get(vip), 200, 'active uid-less VIP');
assert.equal(response.headers.get('content-type'), 'audio/mpeg');
assert.deepEqual(Buffer.from(await response.arrayBuffer()), bytes);
await status(remove(vip), deny, 'VIP cannot delete');
await status(remove(admin), deny, 'active file protected');
const replacement = path.replace('clip-1', 'clip-2');
await status(put(admin, replacement, 'audio/mpeg', bytes), 200, 'upload replacement');
await status(get(vip, replacement), deny, 'unpublished replacement');
await status(get(vip), 200, 'first version still available');
await status(publish('clip-2'), 200, 'swap');
await status(get(vip), deny, 'obsolete');
await status(get(vip, replacement), 200, 'replacement');
await status(remove(admin), [200, 204], 'clean up obsolete');
await status(commit([{ update: { name: parent, fields } }, { delete: child }]), 200, 'detach');
await status(get(vip, replacement), deny, 'detached');
await status(remove(admin, replacement), [200, 204], 'clean up detached');
await status(put(admin, path, 'audio/mpeg', bytes), 200, 'new upload');
await status(publish('clip-1'), 200, 'link again');
await status(commit([{ delete: parent }, { delete: child }]), 200, 'delete prediction');
await status(get(vip), deny, 'no parent');
await status(remove(admin), [200, 204], 'clean up after parent deletion');
console.log(
  'VIP access, MP3 round trip (' + bytes.length + ' bytes), replacement and removal passed.',
);
