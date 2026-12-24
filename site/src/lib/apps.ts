import type { Lang } from './i18n';

/** TwinKeys Remote on the App Store. */
export const REMOTE_APP_ID = '6832469018';

export function remoteStoreUrl(lang: Lang): string {
  return `https://apps.apple.com/${lang === 'ja' ? 'jp/' : ''}app/twinkeys-remote/id${REMOTE_APP_ID}`;
}

interface Page {
  lang: Lang;
  /** Absolute address of the page the data is on. */
  page: string;
  /** Absolute address of a file of this site. */
  file: (path: string) => string;
  /** Version on the download button. */
  version: string;
  downloadUrl: string;
  licenseUrl: string;
  macDescription: string;
  remoteDescription: string;
}

/**
 * The two apps for search engines (https://schema.org/SoftwareApplication).
 * The price and the OS versions repeat docs/appstore/listing.json, Package.swift and iOS/project.yml:
 * tests/apps.test.ts fails when they no longer match. No rating is given, because there is none to quote.
 */
export function appsData(p: Page) {
  const publisher = { '@type': 'Organization', name: 'SEVENTHWELL', url: 'https://seventh-well.com/' };
  const suffix = p.lang === 'ja' ? '-ja' : '';
  return {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'SoftwareApplication',
        name: 'TwinKeys',
        url: p.page,
        description: p.macDescription,
        image: p.file('apple-touch-icon.png'),
        screenshot: p.file(`images/main-light${suffix}.png`),
        applicationCategory: 'MultimediaApplication',
        operatingSystem: 'macOS 13',
        softwareVersion: p.version,
        inLanguage: ['en', 'ja'],
        downloadUrl: p.downloadUrl,
        license: p.licenseUrl,
        offers: { '@type': 'Offer', price: 0, priceCurrency: 'JPY' },
        publisher,
      },
      {
        '@type': 'SoftwareApplication',
        name: 'TwinKeys Remote',
        url: p.page,
        description: p.remoteDescription,
        screenshot: p.file('images/remote-session.png'),
        applicationCategory: 'MultimediaApplication',
        operatingSystem: 'iOS 17, iPadOS 17, watchOS 10',
        inLanguage: ['en', 'ja'],
        installUrl: remoteStoreUrl(p.lang),
        offers: { '@type': 'Offer', price: 1000, priceCurrency: 'JPY', url: remoteStoreUrl(p.lang) },
        publisher,
      },
    ],
  };
}
