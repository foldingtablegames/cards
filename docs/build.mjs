// Builds docs.foldingtable.cards into _site/.
//
//   node build.mjs
//
// All Folding Table documentation now lives on the Folding Table Games site,
// https://foldingtable.games: the player guide first, and a Developers section
// for architecture, hosting and releases. Its source is the site/ folder of
// foldingtablegames/.github. This old docs domain only redirects there, so
// links to its pages keep working.
//
// Each old page becomes a small page that sends the browser on (keeping any
// #section), with a plain link for anyone whose browser doesn't follow it.
// 404.html catches every other address.

import { mkdir, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.dirname(fileURLToPath(import.meta.url));
const out = path.join(root, '_site');

const args = process.argv.slice(2);
const i = args.indexOf('--cname');
const cname = i >= 0 ? args[i + 1] : 'docs.foldingtable.cards';

const home = 'https://foldingtable.games';

// Old page on docs.foldingtable.cards -> its new home.
const redirects = {
  'index.html': `${home}/guide/`,
  'self-hosting.html': `${home}/developers/self-hosting.html`,
  'caprover.html': `${home}/developers/caprover.html`,
  '404.html': `${home}/guide/`,
};

const esc = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

const page = (target) => `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>The Folding Table docs have moved</title>
<meta name="robots" content="noindex">
<link rel="canonical" href="${esc(target)}">
<meta http-equiv="refresh" content="0; url=${esc(target)}">
<script>location.replace(${JSON.stringify(target)} + location.hash);</script>
<style>body{font:17px/1.5 system-ui,sans-serif;background:#F1EEE7;color:#1F1E1C;max-width:36em;margin:15vh auto;padding:0 24px}a{color:#A9554A}</style>
</head>
<body>
<p>The Folding Table docs have moved to <a href="${esc(target)}">foldingtable.games</a>.</p>
</body>
</html>
`;

await rm(out, { recursive: true, force: true });
await mkdir(out, { recursive: true });
for (const [file, target] of Object.entries(redirects)) {
  await writeFile(path.join(out, file), page(target));
}
await writeFile(path.join(out, 'CNAME'), `${cname}\n`);
await writeFile(path.join(out, '.nojekyll'), '');
console.log(`Built ${Object.keys(redirects).length} redirect pages into ${path.relative(root, out)}/`);
