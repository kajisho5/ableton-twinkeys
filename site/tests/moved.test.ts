import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MOVED, NEW_SITE, movedPage } from '../scripts/moved.mjs';
import { PAGES } from '../src/lib/i18n.ts';
import config from '../astro.config.mjs';

test('every page of the site has a page at the old address that sends the reader on', () => {
  const pages = ['', 'ja/'].flatMap((lang) => PAGES.map((page) => lang + (page === 'home' ? '' : `${page}/`)));
  assert.deepEqual([...MOVED].sort(), pages.sort());
  assert.equal(NEW_SITE, `${config.site}/`);
});

test('the old page keeps the heading in the address and works without JavaScript', () => {
  const html = movedPage('ja/guide/');
  assert.match(html, /location\.replace\("https:\/\/twinkeys\.seventh-well\.com\/ja\/guide\/" \+ location\.search \+ location\.hash\)/);
  assert.match(html, /http-equiv="refresh" content="0; url=https:\/\/twinkeys\.seventh-well\.com\/ja\/guide\/"/);
});
