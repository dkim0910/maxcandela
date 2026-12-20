import { DEVELOPER_ID, SITE_NAME, SITE_ORIGIN, SITE_URL } from './site';
import { firstPublished, lastModified } from './git';

/**
 * The app, by reference. The full SoftwareApplication node is defined once,
 * on the home page (`app/page.tsx`, @id `/#app`); other pages point at that
 * @id so engines that merge by @id see one entity. Type, name and url ride
 * along so the reference is never a bare dangling @id on a page that does not
 * define it.
 */
export const APP_REF = {
  '@type': 'SoftwareApplication',
  '@id': `${SITE_ORIGIN}#app`,
  name: SITE_NAME,
  url: SITE_ORIGIN,
};

const ORG_REF = { '@id': `${SITE_ORIGIN}#organization` };
const DEVELOPER_REF = { '@id': DEVELOPER_ID };

/**
 * An informational page: TechArticle with git-derived dates, so `dateModified`
 * and the route's sitemap `<lastmod>` are the same value by construction (two
 * freshness dates that disagree is the pattern that gets the signal discarded).
 * `source` is the page's own file, relative to apps/web.
 */
export function articleSchema({
  path,
  headline,
  description,
  source,
  section,
  keywords,
}: {
  path: string;
  headline: string;
  description: string;
  source: string;
  section: string;
  keywords: string[];
}) {
  return {
    '@context': 'https://schema.org',
    '@type': 'TechArticle',
    '@id': `${SITE_URL}${path}#article`,
    headline,
    description,
    mainEntityOfPage: { '@type': 'WebPage', '@id': `${SITE_URL}${path}` },
    datePublished: firstPublished(source).toISOString(),
    dateModified: lastModified(source).toISOString(),
    image: `${SITE_URL}/og.png`,
    inLanguage: 'en-US',
    author: DEVELOPER_REF,
    publisher: ORG_REF,
    about: APP_REF,
    articleSection: section,
    keywords,
  };
}

/**
 * A comparison page: a WebPage about our app that mentions the other one, so
 * "X alternative" resolves to this entity. Deliberately no Review or rating —
 * a self-written review of a competitor is exactly what Google ignores.
 *
 * `competitor` is the other app's name only. Its website used to ride along
 * as `mentions.url`; removed 2026-12-19 with the visible links (Daniel: no
 * URL on this site points at a competitor). Nothing shows that the URL earned
 * us anything, so do not put it back.
 */
export function comparisonSchema({
  path,
  name,
  description,
  source,
  competitor,
}: {
  path: string;
  name: string;
  description: string;
  source: string;
  competitor: string;
}) {
  return {
    '@context': 'https://schema.org',
    '@type': 'WebPage',
    '@id': `${SITE_URL}${path}#webpage`,
    url: `${SITE_URL}${path}`,
    name,
    description,
    inLanguage: 'en-US',
    isPartOf: { '@id': `${SITE_ORIGIN}#website` },
    breadcrumb: { '@id': `${SITE_URL}${path}#breadcrumb` },
    dateModified: lastModified(source).toISOString(),
    about: APP_REF,
    mentions: { '@type': 'SoftwareApplication', name: competitor },
  };
}

/** Long-form date for a visible "Last updated" line, from the page's git date. */
export function updatedLabel(source: string): string {
  return lastModified(source).toLocaleDateString('en-US', {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
    timeZone: 'UTC',
  });
}
