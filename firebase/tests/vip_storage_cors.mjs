import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const cors = JSON.parse(await readFile(new URL('../storage.cors.json', import.meta.url), 'utf8'));

test('VIP audio supports authenticated reads from all CHOLOTO web origins', () => {
  // Browsers send only the origin, even for an app hosted under /choloto-3/.
  const origins = [
    'https://app.choloto.com',
    'https://ladministrateur.choloto.com',
    'https://choloto-6aa5b.web.app',
    'https://choloto-6aa5b.firebaseapp.com',
    new URL('https://louvenslouis.github.io/choloto-3/vip').origin,
  ];
  assert.equal(cors.length, 1);
  const [rule] = cors;
  assert.deepEqual(new Set(rule.origin), new Set(origins));
  assert.deepEqual(new Set(rule.method), new Set(['GET', 'HEAD']));
  for (const name of [
    'Authorization',
    'Range',
    'Content-Type',
    'Content-Range',
    'Content-Length',
    'X-Firebase-Storage-Version',
    'X-Firebase-AppId',
  ]) {
    assert.ok(rule.responseHeader.includes(name), name);
  }
});
