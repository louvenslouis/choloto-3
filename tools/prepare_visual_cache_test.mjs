import assert from 'node:assert/strict';
import {mkdtemp, mkdir, readFile, rm, writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import test from 'node:test';
import vm from 'node:vm';
import {webcrypto} from 'node:crypto';
import {prepareVisualCache} from './prepare_visual_cache.mjs';

const logo = 'assets/assets/images/home/logo.webp';
const ball = 'assets/assets/images/ball.png';

for (const base of ['/', '/choloto-3/']) {
  test('cache follows file content under ' + base, async t => {
    const dir = await mkdtemp(join(tmpdir(), 'choloto-public-'));
    t.after(() => rm(dir, {recursive: true, force: true}));
    const index = await readFile(new URL('../web/index.html', import.meta.url));
    const save = (file, data) => writeFile(join(dir, file), data);
    await mkdir(join(dir, 'assets/assets/images/home'), {recursive: true});
    await save('index.html', index);
    await save(logo, 'original');
    await save(ball, 'unchanged');
    await save('youtube-feed.json', 'feed');
    await save('main.dart.js', 'app');
    await save('version.json', '{"version":"1"}');

    const scope = 'https://example.test' + base;
    const files = new Map();
    const network = [];
    const cache = {
      keys: async () => Array.from(files.keys(), url => ({url})),
      match: async key => files.get(key)?.clone(),
      put: async (key, value) => files.set(key, value),
      delete: async ({url}) => files.delete(url),
    };
    async function launch() {
      const {worker, revisions} = await prepareVisualCache(dir);
      assert.deepEqual(Object.keys(revisions), [ball, logo]);
      assert.ok((await readFile(join(dir, 'index.html'), 'utf8')).includes(worker));
      const handlers = {};
      const tasks = [];
      vm.runInNewContext(await readFile(join(dir, worker), 'utf8'), {
        URL, crypto: webcrypto,
        self: {
          registration: {scope},
          clients: {claim: async () => {}},
          addEventListener: (name, fn) => { handlers[name] = fn; },
        },
        caches: {open: async name => {
          assert.equal(name, 'choloto-visuals:' + scope);
          return cache;
        }},
        fetch: async input => {
          const url = new URL(input);
          const path = url.pathname.slice(base.length);
          assert.equal(url.searchParams.get('v'), revisions[path]);
          network.push(path);
          return new Response(await readFile(join(dir, path)));
        },
      });
      const waitUntil = task => tasks.push(task);
      handlers.activate({waitUntil});
      await Promise.all(tasks);
      async function visit(file) {
        let result;
        handlers.fetch({request: new Request(scope + file), waitUntil,
          respondWith: response => {result = response;}});
        await Promise.all(tasks);
        return (await result)?.text();
      }
      return {visit, worker};
    }

    const first = await launch();
    assert.deepEqual(await Promise.all([first.visit(logo), first.visit(logo)]),
      ['original', 'original']);
    assert.equal(await first.visit(ball), 'unchanged');
    assert.deepEqual(network, [logo, ball]);
    network.length = 0;
    await save('version.json', '{"version":"2"}');
    const second = await launch();
    assert.equal(first.worker, second.worker);
    await second.visit(logo);
    await second.visit(ball);
    assert.deepEqual(network, []);
    await save(logo, 'updated');
    const third = await launch();
    assert.notEqual(second.worker, third.worker);
    assert.equal(await third.visit(logo), 'updated');
    assert.equal(await third.visit(ball), 'unchanged');
    assert.equal(await third.visit('youtube-feed.json'), undefined);
    assert.equal(await third.visit('main.dart.js'), undefined);
    assert.deepEqual(network, [logo]);
    assert.equal(files.size, 2);
  });
}
