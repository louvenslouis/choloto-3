// prepare_visual_cache.mjs prepends the public files and their SHA-256 hashes.
// Keep one cache per app scope, independent of the Flutter release number.
const scope = self.registration.scope;
const cacheName = 'choloto-visuals:' + scope;
const files = new Map(Object.entries(revisions).map(([path, hash]) => [
  new URL(encodeURI(path), scope).href, hash,
]));
const pending = new Map();
const keyFor = hash => new URL('__visuals__/' + hash, scope).href;

self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', event => {
  event.waitUntil(self.clients.claim());
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    const keep = new Set(Array.from(files.values(), keyFor));
    const old = (await cache.keys()).filter(request => !keep.has(request.url));
    await Promise.all(old.map(request => cache.delete(request)));
  })().catch(() => {}));
});

async function store(cache, hash, response) {
  // A CDN may still serve a previous release or a 200 HTML route fallback.
  // Verify the bytes off the display path before keeping them indefinitely.
  const bytes = await response.clone().arrayBuffer();
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
  const actual = Array.from(digest, b => b.toString(16).padStart(2, '0')).join('');
  if (actual === hash) await cache.put(keyFor(hash), response);
}

async function load(url, hash) {
  let cache;
  try {
    cache = await caches.open(cacheName);
    const hit = await cache.match(keyFor(hash));
    if (hit) return {response: hit};
  } catch {
    // Storage may be unavailable even when service workers are supported.
  }
  // The query also separates revisions in the ordinary HTTP cache.
  const response = await fetch(url + '?v=' + hash);
  const saved = cache && response.status === 200 && !response.redirected
    ? store(cache, hash, response.clone()).catch(() => {})
    : undefined;
  return {response, saved};
}

self.addEventListener('fetch', event => {
  const request = event.request;
  const hash = files.get(request.url);
  if (!hash || request.method !== 'GET' || request.mode === 'navigate' ||
      request.headers.has('range') || request.headers.has('authorization')) return;

  // The preload, multiple widgets and even different tabs can race on a miss.
  let task = pending.get(hash);
  if (!task) {
    task = load(request.url, hash);
    pending.set(hash, task);
    event.waitUntil(task.then(result => result.saved)
      .finally(() => pending.delete(hash)));
  }
  event.respondWith(task.then(result => result.response.clone()));
});
