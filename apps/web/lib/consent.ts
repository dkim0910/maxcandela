// Cookie consent for Google Analytics and AdSense (Google Consent Mode v2).
//
// Two layers, on purpose:
//
// 1. The LEGAL default is Google's, by IP. `CONSENT_BOOTSTRAP` (inline, first
//    thing in <body>, before any Google tag) sets all four signals to
//    `denied` for the EEA, the UK and Switzerland via Consent Mode's `region`
//    list, and `granted` everywhere else — which is what the site did before
//    consent existed. Google resolves the region from the visitor's IP.
// 2. The BAR is ours, and a static site has no IP to look at, so it is shown
//    on a time-zone guess (`consentBarApplies`). A wrong guess costs little
//    either way: a European visitor in a non-European zone is still denied by
//    layer 1, and a non-European visitor in a European zone sees a bar.
//
// A stored choice (localStorage, `CONSENT_KEY`) overrides both, everywhere,
// and the footer's "Cookie settings" re-opens the bar to change it.
//
// AdSense is not in the static HTML any more: the bootstrap injects it only
// when ads may run — an accepted choice, or no choice and no bar — and only
// while ADSENSE_ENABLED is true (it is off until AdSense approves the site). Analytics
// still loads for everyone (components/Analytics.tsx) and obeys the consent
// state, so with consent denied gtag sets no cookies (Consent Mode's
// "advanced" behaviour: cookieless pings only).
//
// Every storage access is guarded: with site data blocked, merely touching
// localStorage throws, and an uncaught throw takes the page down.

export const CONSENT_KEY = 'maxcandela.consent';
export type ConsentChoice = 'granted' | 'denied';

// Google AdSense publisher ID (public — ships in the client script).
export const ADSENSE_CLIENT = 'ca-pub-7400069037778721';

// OFF since 2026-12-14. AdSense rejected the site on 2026-10-20 ("Low value
// content"), so the loader served no ads and only cost every non-European
// visitor a third-party script and its cookies. Ownership stays proven by the
// `google-adsense-account` meta tag (layout.tsx) and /ads.txt, which is what
// a review needs. Set this back to `true` once AdSense approves the site (or
// if its console asks for the code); nothing else has to change.
export const ADSENSE_ENABLED = false;
const ADSENSE_SRC = `https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=${ADSENSE_CLIENT}`;

/** EEA (EU 27 + Iceland, Liechtenstein, Norway), the UK and Switzerland. */
export const CONSENT_REGIONS = [
  'AT', 'BE', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', 'HU',
  'IE', 'IT', 'LV', 'LT', 'LU', 'MT', 'NL', 'PL', 'PT', 'RO', 'SK', 'SI', 'ES',
  'SE', 'IS', 'LI', 'NO', 'GB', 'CH',
];

// Zones outside "Europe/" that belong to the countries above (Canaries,
// Madeira, Azores, Iceland, Cyprus's canonical zones, Svalbard).
const EXTRA_ZONES = [
  'Atlantic/Canary', 'Atlantic/Madeira', 'Atlantic/Azores', 'Atlantic/Reykjavik',
  'Atlantic/Faroe', 'Asia/Nicosia', 'Asia/Famagusta', 'Arctic/Longyearbyen',
];

/**
 * The bootstrap, as a self-contained inline script. Built from the constants
 * above so the region list, key and AdSense URL exist once. `gtag` must push
 * the `arguments` object itself — gtag.js ignores plain arrays.
 */
export const CONSENT_BOOTSTRAP = `
window.dataLayer = window.dataLayer || [];
function gtag(){dataLayer.push(arguments);}
gtag('consent', 'default', {
  ad_storage: 'denied', analytics_storage: 'denied',
  ad_user_data: 'denied', ad_personalization: 'denied',
  region: ${JSON.stringify(CONSENT_REGIONS)},
  wait_for_update: 500
});
gtag('consent', 'default', {
  ad_storage: 'granted', analytics_storage: 'granted',
  ad_user_data: 'granted', ad_personalization: 'granted'
});
(function () {
  var choice = null, zone = '';
  try { choice = localStorage.getItem(${JSON.stringify(CONSENT_KEY)}); } catch (e) {}
  try { zone = Intl.DateTimeFormat().resolvedOptions().timeZone || ''; } catch (e) {}
  if (choice === 'granted' || choice === 'denied') {
    gtag('consent', 'update', {
      ad_storage: choice, analytics_storage: choice,
      ad_user_data: choice, ad_personalization: choice
    });
  } else {
    choice = null;
  }
  var bar = zone.indexOf('Europe/') === 0 || ${JSON.stringify(EXTRA_ZONES)}.indexOf(zone) !== -1;
  if (${ADSENSE_ENABLED} && (choice === 'granted' || (choice === null && !bar))) {
    var s = document.createElement('script');
    s.async = true;
    s.src = ${JSON.stringify(ADSENSE_SRC)};
    s.crossOrigin = 'anonymous';
    document.head.appendChild(s);
  }
})();
`;

/** Does the bar apply to this visitor? A time-zone guess; see the header. */
export function consentBarApplies(): boolean {
  let zone = '';
  try {
    zone = Intl.DateTimeFormat().resolvedOptions().timeZone || '';
  } catch {
    // No Intl time zone — treat as outside Europe; layer 1 still applies.
  }
  return zone.startsWith('Europe/') || EXTRA_ZONES.includes(zone);
}

export function readConsent(): ConsentChoice | null {
  try {
    const value = localStorage.getItem(CONSENT_KEY);
    return value === 'granted' || value === 'denied' ? value : null;
  } catch {
    return null;
  }
}

/**
 * Record a choice and apply it now: update all four signals, and load
 * AdSense on an accept if the bootstrap held it back. A reject after ads
 * have loaded takes effect for this page through the consent update, and
 * the next page load leaves AdSense out entirely.
 */
export function setConsent(choice: ConsentChoice) {
  try {
    localStorage.setItem(CONSENT_KEY, choice);
  } catch {
    // Storage blocked — the choice holds for this page only.
  }
  const w = window as unknown as { gtag?: (...args: unknown[]) => void };
  w.gtag?.('consent', 'update', {
    ad_storage: choice,
    analytics_storage: choice,
    ad_user_data: choice,
    ad_personalization: choice,
  });
  if (ADSENSE_ENABLED && choice === 'granted' && !document.querySelector(`script[src="${ADSENSE_SRC}"]`)) {
    const s = document.createElement('script');
    s.async = true;
    s.src = ADSENSE_SRC;
    s.crossOrigin = 'anonymous';
    document.head.appendChild(s);
  }
}

/** Event the footer's "Cookie settings" fires to re-open the bar. */
export const OPEN_CONSENT_EVENT = 'maxcandela:open-consent';
