import type { Metadata, Viewport } from 'next';
import Analytics from '@/components/Analytics';
import BoostProvider from '@/components/BoostProvider';
import ConsentBar from '@/components/ConsentBar';
import { ADSENSE_CLIENT, CONSENT_BOOTSTRAP } from '@/lib/consent';
import {
  APP_STORE_URL,
  DEVELOPER_ID,
  DEVELOPER_NAME,
  OG_IMAGE_ALT,
  SITE_NAME,
  SITE_ORIGIN,
  SITE_URL,
} from '@/lib/site';
import './globals.css';

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  // ≤ 60 characters so Google shows it whole (the OG/Twitter titles below can
  // run longer — social cards don't cut at 60).
  title: 'MaxCandela — Mac menu-bar toolbox with XDR brightness boost',
  description:
    '27 Mac tools under one menu-bar icon. Keep Awake, focus timer, clipboard tools and more — free. Pro: screenshots, clipboard manager, XDR brightness boost.',
  applicationName: SITE_NAME,
  // AdSense's site-ownership check. The loader script used to prove it by
  // sitting in the static HTML; since consent it is injected at runtime
  // (lib/consent.ts), so the meta tag — Google's documented alternative —
  // carries the proof instead.
  other: { 'google-adsense-account': ADSENSE_CLIENT },
  // Self-referential canonical for the HOMEPAGE only. Every child route MUST
  // override this with its own path — metadata is inherited, so a child that
  // omits `alternates` silently tells Google it is a duplicate of the home
  // page. That was live for weeks and is why the secondary pages never
  // indexed; see the per-page `alternates` in app/*/page.tsx.
  alternates: {
    canonical: '/',
  },
  // Opt in to full-size image and text previews. Without max-image-preview
  // Google may fall back to a thumbnail-or-nothing preview (and does so by
  // default for EU traffic), which suppresses og.png on a product whose whole
  // pitch is visual. Bing honours the generic `robots` tag.
  robots: {
    index: true,
    follow: true,
    googleBot: {
      index: true,
      follow: true,
      'max-image-preview': 'large',
      'max-snippet': -1,
      'max-video-preview': -1,
    },
  },
  openGraph: {
    title: 'MaxCandela — Menu-bar toolbox for Mac, with an XDR brightness boost',
    description:
      '27 Mac tools under one menu-bar icon — 14 of them free. Pro adds screenshots with markup, a clipboard manager, per-app volume and an XDR brightness boost.',
    url: SITE_ORIGIN,
    siteName: SITE_NAME,
    type: 'website',
    locale: 'en_US',
    images: [{ url: '/og.png', width: 1200, height: 630, alt: OG_IMAGE_ALT }],
  },
  twitter: {
    card: 'summary_large_image',
    title: 'MaxCandela — Menu-bar toolbox for Mac, with an XDR brightness boost',
    description:
      '27 Mac tools under one menu-bar icon — 14 of them free. Pro adds screenshots with markup, a clipboard manager, per-app volume and an XDR brightness boost.',
    images: ['/og.png'],
  },
};

// themeColor lives on `viewport`, not `metadata`, since Next 14 — setting it in
// `metadata` is silently ignored and logs a warning at build.
export const viewport: Viewport = {
  themeColor: '#0a0c0f',
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    // suppressHydrationWarning: browser extensions inject attributes into
    // <html> and <body> before React hydrates (data-hwp-extension, Grammarly's
    // data-gr-ext-installed, …), which would otherwise trigger spurious
    // hydration-mismatch warnings. This only suppresses attribute mismatches
    // on these two elements — real hydration bugs elsewhere still surface.
    <html lang="en" data-scroll-behavior="smooth" suppressHydrationWarning>
      <body suppressHydrationWarning>
        {/* Consent Mode defaults, first in <body> so they are set before any
            Google tag can run: gtag.js loads lazily after window.onload, and
            this script is now the only thing that loads AdSense — as a plain
            element it creates, since AdSense rejects the data-nscript
            attribute next/script adds. A native inline <script> runs as soon
            as the parser reaches it. See lib/consent.ts; /privacy/ discloses
            both tags, keep the two in step. */}
        <script dangerouslySetInnerHTML={{ __html: CONSENT_BOOTSTRAP }} />
        {/* Site-wide identity only. The SoftwareApplication node describes the
            *home page*, so it lives in app/page.tsx — emitting it from here put
            it on /privacy/ and /terms/ too, where each legal page claimed to be
            the app's own page. Structured data must describe the page it is on. */}
        <script
          type="application/ld+json"
          dangerouslySetInnerHTML={{ __html: JSON.stringify(siteSchema) }}
        />
        <Analytics />
        <BoostProvider>{children}</BoostProvider>
        <ConsentBar />
      </body>
    </html>
  );
}

// Organization + WebSite: the entity-resolution pair both Google and Bing use
// to connect maxcandela.com, the brand name, and the App Store listing. Linked
// by @id rather than nested so each node stays addressable.
const siteSchema = {
  '@context': 'https://schema.org',
  '@graph': [
    {
      '@type': 'Organization',
      '@id': `${SITE_ORIGIN}#organization`,
      name: SITE_NAME,
      url: SITE_ORIGIN,
      logo: `${SITE_URL}/brand.png`,
      description:
        'MaxCandela makes a menu-bar toolbox for Mac: 27 small tools under one icon, 14 of them free, including an XDR brightness boost for MacBook Pro.',
      // The only contact channel the site publishes. A contactPoint gives the
      // entity somewhere to resolve to beyond a name and a logo; `url` rather
      // than the address itself, because /support/ is the page that stays
      // correct if the alias ever changes.
      contactPoint: {
        '@type': 'ContactPoint',
        contactType: 'customer support',
        url: `${SITE_URL}/support/`,
        availableLanguage: 'en',
      },
      sameAs: [APP_STORE_URL],
    },
    {
      // The developer: the seller named on the App Store listing. The app and
      // the guides name it as their author.
      '@type': 'Organization',
      '@id': DEVELOPER_ID,
      name: DEVELOPER_NAME,
      description: 'The developer of MaxCandela and its seller on the Mac App Store.',
    },
    {
      '@type': 'WebSite',
      '@id': `${SITE_ORIGIN}#website`,
      name: SITE_NAME,
      url: SITE_ORIGIN,
      inLanguage: 'en-US',
      publisher: { '@id': `${SITE_ORIGIN}#organization` },
    },
  ],
};
