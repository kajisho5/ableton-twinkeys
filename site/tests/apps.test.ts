// The app data for search engines (site/src/lib/apps.ts) must match what the apps really are. Run: npm test
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { appsData, remoteStoreUrl, REMOTE_APP_ID } from '../src/lib/apps.ts';

const repo = (path: string) => readFileSync(new URL(`../../${path}`, import.meta.url), 'utf8');
const listing = JSON.parse(repo('docs/appstore/listing.json'));
const data = (lang: 'en' | 'ja') =>
  appsData({
    lang, page: 'https://example.com/', file: (p) => `https://example.com/${p}`, version: '9.9.9',
    downloadUrl: 'https://example.com/dmg', licenseUrl: 'https://example.com/license',
    macDescription: 'mac', remoteDescription: 'remote',
  })['@graph'];

test('the App Store id is the one of TwinKeys Remote, in the link of both languages', () => {
  assert.equal(REMOTE_APP_ID, String(listing.app.id));
  assert.equal(remoteStoreUrl('en'), `https://apps.apple.com/app/twinkeys-remote/id${listing.app.id}`);
  assert.equal(remoteStoreUrl('ja'), `https://apps.apple.com/jp/app/twinkeys-remote/id${listing.app.id}`);
});

test('the price and currency are those set in App Store Connect; the Mac app is free', () => {
  const [mac, remote] = data('ja');
  assert.equal(remote.offers.price, Number(listing.price.customerPrice));
  assert.equal(remote.offers.priceCurrency, listing.price.currency);
  assert.equal(mac.offers.price, 0);
});

test('the OS versions are the ones the apps are built for', () => {
  const [mac, remote] = data('en');
  const project = repo('iOS/project.yml');
  const major = (os: string) => new RegExp(`^\\s+${os}: "(\\d+)`, 'm').exec(project)?.[1];
  assert.equal(remote.operatingSystem, `iOS ${major('iOS')}, iPadOS ${major('iOS')}, watchOS ${major('watchOS')}`);
  assert.equal(mac.operatingSystem, `macOS ${/\.macOS\(\.v(\d+)\)/.exec(repo('Package.swift'))?.[1]}`);
});
