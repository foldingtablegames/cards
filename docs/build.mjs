// Builds the Folding Table documentation site (docs.foldingtable.cards)
// into _site/.
//
//   node build.mjs --assets <path to site/src/assets in foldingtablegames/.github>
//
// Pages come from the markdown files in this folder (README.md is this
// folder's own guide, not a docs page). The theme — stylesheet, fonts,
// icons — is copied from the Folding Table Games site source (site/ in
// foldingtablegames/.github) at build time, so the docs always look like
// the site and the app. The
// version shown in the footer comes from ../VERSION, which the release
// workflow tags on every merge to main, so the published docs always
// describe the current release.

import { cp, mkdir, readdir, readFile, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const root = path.dirname(fileURLToPath(import.meta.url));
const out = path.join(root, '_site');

const args = process.argv.slice(2);
const argValue = (name) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};

const config = {
  assets: argValue('--assets') || process.env.DOCS_ASSETS,
  cname: argValue('--cname') || 'docs.foldingtable.cards',
  siteUrl: 'https://docs.foldingtable.cards',
  playUrl: 'https://foldingtable.cards/',
  homeUrl: 'https://foldingtable.games',
  cardsRepo: 'https://github.com/foldingtablegames/cards',
  version: (await readFile(path.join(root, '..', 'VERSION'), 'utf8')).trim(),
};

// marked comes from the site source's node_modules (npm ci there
// first) so the cards repository carries no lockfile of its own.
const markedDir = argValue('--marked') || process.env.DOCS_MARKED_DIR;
const require = createRequire(import.meta.url);
const { Marked } = require(markedDir ? path.join(path.resolve(markedDir), 'marked') : 'marked');

// ---------------------------------------------------------------- helpers

const esc = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

const slugify = (s) =>
  s.toLowerCase().replace(/<[^>]+>/g, '').replace(/&[a-z]+;/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');

function frontMatter(src) {
  const m = /^---\n([\s\S]*?)\n---\n?/.exec(src);
  if (!m) return { data: {}, body: src };
  const data = {};
  for (const line of m[1].split('\n')) {
    const i = line.indexOf(':');
    if (i > 0) {
      const v = line.slice(i + 1).trim();
      const k = line.slice(0, i).trim();
      data[k] = k === 'order' ? Number(v) : v;
    }
  }
  return { data, body: src.slice(m[0].length) };
}

/** A Markdown renderer that ids headings, collects them for the TOC, and
 *  rewrites links: sibling docs pages by name, everything else into the
 *  cards repository on GitHub. */
function markdown({ pages } = {}) {
  const headings = [];
  const marked = new Marked({ gfm: true });
  marked.use({
    renderer: {
      heading({ tokens, depth }) {
        const html = this.parser.parseInline(tokens);
        const id = slugify(html);
        if (depth === 2) headings.push({ id, text: html.replace(/<[^>]+>/g, '') });
        return `<h${depth} id="${id}">${html}</h${depth}>\n`;
      },
      link({ href, title, tokens }) {
        const text = this.parser.parseInline(tokens);
        let target = href;
        if (/\.md($|#)/.test(href)) {
          // A sibling docs page (or an anchor into one).
          const [file, hash] = href.split('#');
          const page = pages?.find((p) => `${p.slug}.md` === file.replace(/^.\//, ''));
          target = page ? `${page.slug}.html${hash ? `#${hash}` : ''}` : href;
        } else if (/\.html($|#)/.test(href)) {
          // A link to a rendered docs page — leave it relative.
          target = href;
        } else if (!/^(https?:|mailto:|#)/.test(href)) {
          target = `${config.cardsRepo}/blob/main/${href.replace(/^.\//, '')}`;
        }
        const external = /^https?:/.test(target);
        return `<a href="${esc(target)}"${title ? ` title="${esc(title)}"` : ''}${external ? ' rel="noopener"' : ''}>${text}</a>`;
      },
    },
  });
  return { render: (src) => marked.parse(src), headings };
}

// The mark: a Table Red tabletop over crossed legs (72 x 54 units).
const mark = (legs = '#1F1E1C', top = '#A9554A') =>
  `<svg viewBox="0 0 72 54" aria-hidden="true"><rect width="72" height="10" fill="${top}"/><polygon fill="${legs}" points="10,10 20,10 62,54 52,54"/><polygon fill="${legs}" points="52,10 62,10 20,54 10,54"/></svg>`;

const arrow = '<span class="arrow" aria-hidden="true">→</span>';

// ---------------------------------------------------------------- layout

const nav = [
  ['Folding Table Games', config.homeUrl],
  ['Rules', `${config.homeUrl}/games/`],
  ['Guide', `${config.homeUrl}/guide/`],
];

function layout({ file, title, description, body }) {
  const depth = file.split('/').length - 1;
  const r = (p) => '../'.repeat(depth) + p;
  const fullTitle = title ? `${title} · Folding Table docs` : 'Folding Table docs';
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(fullTitle)}</title>
<meta name="description" content="${esc(description || 'Documentation for Folding Table, the classic card games collection.')}">
<meta name="theme-color" content="#F1EEE7">
<link rel="canonical" href="${esc(`${config.siteUrl}/${file.replace(/index\.html$/, '')}`)}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Folding Table Games">
<meta property="og:title" content="${esc(title || 'Folding Table docs')}">
<meta property="og:description" content="${esc(description || 'Documentation for Folding Table.')}">
<link rel="icon" href="${r('assets/icons/favicon.ico')}" sizes="any">
<link rel="icon" href="${r('assets/icons/favicon.svg')}" type="image/svg+xml">
<link rel="preload" href="${r('assets/fonts/inter-tight-latin-600-normal.woff2')}" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="${r('assets/site.css')}">
</head>
<body>
<a class="skip" href="#main">Skip to content</a>
<header class="site-header">
  <div class="wrap grid">
    <a class="brand" href="index.html">${mark()}<span>Folding Table docs</span></a>
    <nav class="nav" aria-label="Main">
      ${nav.map(([label, href]) => `<a href="${esc(href)}" rel="noopener">${esc(label)}</a>`).join('\n      ')}
      <a class="play" href="${esc(config.playUrl)}" rel="noopener">Play now</a>
    </nav>
  </div>
</header>
<main id="main">
${body}
</main>
<footer class="site-footer">
  <div class="wrap grid">
    <div class="f-brand">${mark('#F1EEE7', '#A9554A')}<p>Documentation for Folding Table v${esc(config.version)} — classic card games for the folding table. Free software, no accounts.</p></div>
    <div class="f-col"><h2>Play</h2><ul><li><a href="${esc(config.playUrl)}" rel="noopener">Open Folding Table</a></li><li><a href="${esc(config.homeUrl)}/games/" rel="noopener">All games</a></li><li><a href="${esc(config.homeUrl)}/guide/" rel="noopener">Player guide</a></li></ul></div>
    <div class="f-col"><h2>Docs</h2><ul><li><a href="index.html">About Folding Table</a></li><li><a href="self-hosting.html">Self-hosting</a></li><li><a href="caprover.html">CapRover</a></li></ul></div>
    <div class="f-col"><h2>Source</h2><ul><li><a href="${config.cardsRepo}" rel="noopener">Games repository</a></li><li><a href="${config.cardsRepo}/issues" rel="noopener">Report a bug</a></li><li><a href="${config.homeUrl}/developers/" rel="noopener">Developer docs</a></li></ul></div>
    <div class="f-legal"><span>Folding Table Games is free software, licensed under the GNU GPL v3.0 or later.</span><span>Docs for v${esc(config.version)} · part of <a href="${esc(config.homeUrl)}" rel="noopener">foldingtable.games</a></span></div>
  </div>
</footer>
</body>
</html>
`;
}

function pageHead({ title, summary }) {
  return `<section class="page-head"><div class="wrap grid">
  <div class="crumbs"><a href="index.html">Docs</a></div>
  <div class="titles"><h1>${title}</h1>${summary ? `<p class="summary">${summary}</p>` : ''}</div>
</div></section>`;
}

function docPage({ pages, sidebar, html, headings }) {
  const toc = headings.length > 2
    ? `<aside class="toc"><nav aria-label="On this page"><h2>On this page</h2><ul>${headings.map((h) => `<li><a href="#${h.id}">${esc(h.text)}</a></li>`).join('')}</ul></nav></aside>`
    : '';
  return `<div class="doc"><div class="wrap grid">
  <aside class="sidebar">${sidebar}</aside>
  <article class="prose">${html}</article>
  ${toc}
</div></div>`;
}

// ---------------------------------------------------------------- content

const files = (await readdir(root)).filter((f) => f.endsWith('.md') && f !== 'README.md');
const pages = [];
for (const f of files) {
  const { data, body } = frontMatter(await readFile(path.join(root, f), 'utf8'));
  pages.push({ slug: f.replace(/\.md$/, ''), ...data, body });
}
pages.sort((a, b) => (a.order ?? 999) - (b.order ?? 999) || a.title.localeCompare(b.title));

const sidebar = `<nav aria-label="Docs"><h2>Documentation</h2><ul>${pages
  .map((p) => `<li><a href="${p.slug}.html">${esc(p.title)}</a></li>`)
  .join('')}</ul></nav>`;

for (const p of pages) {
  const md = markdown({ pages });
  const html = md.render(p.body);
  const file = `${p.slug}.html`;
  const current = sidebar.replace(`href="${p.slug}.html"`, `href="${p.slug}.html" aria-current="page"`);
  const crumbs = p.slug === 'index' ? '<a href="index.html">Docs</a>' : '<a href="index.html">Docs</a> / <a href="index.html">Folding Table</a>';
  const head = pageHead({ crumbs: p.slug === 'index' ? '' : crumbs, title: esc(p.title), summary: esc(p.summary) });
  await mkdir(out, { recursive: true });
  await writeFile(path.join(out, file), layout({
    file, title: p.title, description: p.summary,
    body: head + docPage({ pages, sidebar: current, html, headings: md.headings }),
  }));
}

await cp(path.join(config.assets), path.join(out, 'assets'), { recursive: true });
await writeFile(path.join(out, 'CNAME'), `${config.cname}\n`);
await writeFile(path.join(out, '.nojekyll'), '');
console.log(`Built ${pages.length} pages into ${path.relative(process.cwd(), out)}/ for v${config.version}`);
