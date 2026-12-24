import type { APIRoute } from 'astro';
import { PAGES, pageUrl, type Lang, type PageKey } from '../lib/i18n';

// Every page in both languages, each with its counterpart: the same pairs as the hreflang links in Base.astro.
export const GET: APIRoute = ({ site }) => {
  const abs = (lang: Lang, page: PageKey) => new URL(pageUrl(lang, page), site).href;
  const urls = PAGES.flatMap((page) => {
    const links = [['en', abs('en', page)], ['ja', abs('ja', page)], ['x-default', abs('en', page)]]
      .map(([lang, href]) => `<xhtml:link rel="alternate" hreflang="${lang}" href="${href}"/>`)
      .join('');
    return (['en', 'ja'] as const).map((lang) => `<url><loc>${abs(lang, page)}</loc>${links}</url>`);
  });
  const xml = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">
${urls.join('\n')}
</urlset>
`;
  return new Response(xml, { headers: { 'Content-Type': 'application/xml' } });
};
