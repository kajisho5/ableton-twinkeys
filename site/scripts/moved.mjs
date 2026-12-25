// Writes the pages left at the old address (https://kajisho5.github.io/ableton-twinkeys/): each one
// sends the reader to the same page, and the same heading, at the new address.
// The App Store page and copies of the app already installed still open the old address, so keep these.
// Usage: node scripts/moved.mjs <output folder>
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

export const NEW_SITE = 'https://twinkeys.seventh-well.com/';
export const MOVED = ['', 'ja/'].flatMap((lang) => ['', 'guide/', 'releases/', 'privacy/', 'support/'].map((page) => lang + page));

export function movedPage(path) {
  const to = NEW_SITE + path;
  const ja = path.startsWith('ja/');
  return `<!doctype html>
<html lang="${ja ? 'ja' : 'en'}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>TwinKeys</title>
<link rel="canonical" href="${to}">
<script>location.replace(${JSON.stringify(to)} + location.search + location.hash)</script>
<meta http-equiv="refresh" content="0; url=${to}">
</head>
<body><p>${ja ? 'このページは移動しました：' : 'This page has moved: '}<a href="${to}">${to}</a></p></body>
</html>
`;
}

if (import.meta.main) {
  const out = process.argv[2];
  if (!out) throw new Error('Usage: node scripts/moved.mjs <output folder>');
  for (const path of MOVED) {
    mkdirSync(join(out, path), { recursive: true });
    writeFileSync(join(out, path, 'index.html'), movedPage(path));
  }
  writeFileSync(join(out, '404.html'), movedPage(''));
  console.log(`${MOVED.length} pages written to ${out}`);
}
