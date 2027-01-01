import {createHash} from 'node:crypto';
import {readFile, readdir, writeFile} from 'node:fs/promises';
import {join, resolve} from 'node:path';
import {pathToFileURL} from 'node:url';

const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const marker = /const worker = '(?:visuals-[a-f0-9]+\.js)?';/;

// Explicitly restrict the worker to public, packaged artwork and fonts.
// No API responses, user content, executable code or changing data feeds.
function isVisual(path) {
  return /^(?:assets\/assets\/images\/|icons\/).+\.(?:avif|gif|ico|jpe?g|png|svg|webp)$/i.test(path) ||
    /^assets\/.+\.(?:otf|ttf|woff2?)$/i.test(path) ||
    ['Logo_Choloto_509.ico', 'favicon.png', 'assets/FontManifest.json',
      'assets/assets/audios/bingo_fanfare.mp3', 'assets/assets/jsons/Confetti.json',
      'assets/assets/jsons/Bingo_Animation.json'].includes(path);
}

export async function prepareVisualCache(directory) {
  const html = await readFile(join(directory, 'index.html'), 'utf8');
  if (!marker.test(html)) throw new Error('Missing visual worker marker in index.html');
  const paths = (await readdir(directory, {recursive: true})).filter(isVisual).sort();
  if (!paths.some(name => name.startsWith('assets/assets/images/'))) {
    throw new Error('Flutter artwork not found');
  }
  const revisions = {};
  for (const path of paths) revisions[path] = hash(await readFile(join(directory, path)));
  const template = await readFile(new URL('./visual_cache_worker.js', import.meta.url), 'utf8');
  const source = 'const revisions = ' + JSON.stringify(revisions) + ';\n' + template;
  const worker = 'visuals-' + hash(source).slice(0, 24) + '.js';
  await writeFile(join(directory, worker), source);
  await writeFile(join(directory, 'index.html'), html.replace(marker, "const worker = '" + worker + "';"));
  return {worker, revisions};
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const {worker, revisions} = await prepareVisualCache(resolve(process.argv[2] ?? 'build/web'));
  console.log(worker, Object.keys(revisions).length, 'public files');
}
