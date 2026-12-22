import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { APP_STORE_URL, DEVELOPER_NAME } from '@/lib/site';
import { comparisonSchema } from '@/lib/schema';

const PATH = '/betterdisplay-alternative/';
// The h1 says what the reader gains; the <title> carries the query
// ("betterdisplay alternative") and stays ≤ 60 characters so it is not cut.
const TITLE = 'MaxCandela vs BetterDisplay: XDR brightness for $7 less';
const SEO_TITLE = 'BetterDisplay alternative for XDR brightness — MaxCandela';
const DESCRIPTION =
  'MaxCandela brightens a MacBook Pro XDR screen for $14.99, not BetterDisplay’s $21.99: one switch, its own heat protection, on the Mac App Store.';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: SEO_TITLE,
  description: DESCRIPTION,
});

/*
 * This page sells MaxCandela (Daniel, 2026-12-19: the first version read as
 * an advert for the other app). So: no "Choose BetterDisplay if…" list, no
 * link to their site, no "try both", no tour of their features. A fact about
 * BetterDisplay appears only where it is being compared with ours — and it
 * still has to be true. What MaxCandela does not do is said once, plainly,
 * under "Does MaxCandela replace BetterDisplay?", so nobody buys it expecting
 * a monitor manager.
 *
 * Every claim about BetterDisplay below was read on 2026-12-23 from
 * betterdisplay.pro (home page: $21.99 / €19.99, 14-day trial with all
 * features, perpetual licence, Paddle; /guide/licensing/free-and-pro-features/;
 * /guide/tutorials/xdr-and-hdr-brightness-upscaling/: the three methods —
 * direct, color-table, Metal — the per-display switch, the slider above 100%,
 * Calibrate Upscaling, "Use the lowest brightness that meets your needs", and
 * "You also need an active Pro license or app trial") and the README at
 * github.com/waydabber/BetterDisplay ("Many features are available free for
 * non-business use"; Homebrew; Compatibility: v5 macOS 26.3+, v4 13.2+).
 * "Not on the Mac App Store" is from an iTunes Search API query for
 * "betterdisplay" (macSoftware, US) the same day. Earlier checks: 2026-11-22,
 * 2026-12-14 and 2026-12-19, nothing changed in between.
 *
 * Re-check all of them before editing this page, and change CHECKED when you
 * do: a comparison page that misstates a competitor's price is worse than no
 * page. Claims about MaxCandela must match the app and the home page (29
 * tools, 15 free; 14-day trial; $14.99 / $1.99; macOS 15.6).
 *
 * Deliberately left out: anything their pages do not say (whether BetterDisplay
 * manages heat itself, whether its methods work on M5 Pro / M5 Max), and the
 * guide's note that color-table upscaling can clip HDR content — MaxCandela
 * lifts through a colour table too, so that would be a stone thrown from a
 * glass house.
 */
const CHECKED = 'December 23, 2026';

const ROWS: { label: string; ours: string; theirs: string }[] = [
  {
    label: 'Price of the brightness boost',
    ours: '$14.99 once, or $1.99 a month',
    theirs: '$21.99 (€19.99) for the Pro licence, once',
  },
  {
    label: 'What else it does',
    ours: '28 other menu-bar tools: screenshots, a clipboard manager, a focus timer, per-app volume and more',
    theirs: 'Display management: HiDPI scaling, virtual screens, DDC control of external monitors',
  },
  {
    label: 'Where you get it',
    ours: 'Mac App Store: one purchase covers every Mac on your Apple Account',
    theirs: 'Its own website or Homebrew; not on the Mac App Store',
  },
  {
    label: 'Turning it on',
    ours: 'One switch, the first row of the menu',
    theirs: 'Switched on per display, then a slider that goes past 100%; three methods and a calibration tool',
  },
  {
    label: 'Heat',
    ours: 'Eases the boost as the panel warms, switches it off if it gets too hot, brings it back when cool',
    theirs: 'Its guide: “Use the lowest brightness that meets your needs”',
  },
  {
    label: 'Free after the trial',
    ours: '15 tools, Extra Dim included, with no time limit',
    theirs: 'Many features, for non-business use; not the brightness boost',
  },
  {
    label: 'Free trial',
    ours: '14 days of everything',
    theirs: '14 days of everything',
  },
  {
    label: 'macOS',
    ours: '15.6 or later',
    theirs: 'Version 5: 26.3 or later. Version 4: 13.2 or later',
  },
];

export default function BetterDisplayAlternativePage() {
  return (
    <LegalShell path={PATH} title={TITLE} crumb="vs BetterDisplay" updated={CHECKED}>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{
          __html: JSON.stringify(
            comparisonSchema({
              path: PATH,
              name: TITLE,
              description: DESCRIPTION,
              source: 'app/betterdisplay-alternative/page.tsx',
              competitor: 'BetterDisplay',
            }),
          ),
        }}
      />
      <p className="legal-byline">By {DEVELOPER_NAME}, the developer of MaxCandela.</p>
      <p>
        If what you want from BetterDisplay is a MacBook Pro screen that goes
        brighter than macOS normally allows, MaxCandela does that job for{' '}
        <strong>$14.99 once instead of $21.99</strong>. It lights up the same
        reserve the XDR display keeps for HDR, with one switch and nothing to
        set up, and it watches the panel’s heat for you. It is on the Mac App
        Store, free for 14 days, and comes with 28 other menu-bar tools, 15
        of them free with no time limit.
      </p>
      <div className="cta-row">
        <a className="app-store-link" href={APP_STORE_URL} aria-label="Download MaxCandela on the Mac App Store">
          <img
            className="app-store-badge"
            src="/download-on-mac-app-store.svg"
            alt="Download on the Mac App Store"
            width={156}
            height={40}
          />
        </a>
        <Link className="cta cta-secondary" href="/#demo">
          Try the boost in this browser
        </Link>
      </div>

      <h2>Why pick MaxCandela over BetterDisplay</h2>
      <ul>
        <li>
          <strong>It costs $7 less.</strong> The boost is part of
          MaxCandela Pro: $14.99 once, or $1.99 a month if you would rather not
          pay up front. BetterDisplay’s brightness upscaling needs its Pro
          licence, which is $21.99.
        </li>
        <li>
          <strong>One switch, nothing to set up.</strong> Turn Boost On is the
          first row of the ☀️ menu, and it takes the screen as bright as macOS
          allows at that moment. There is no method to choose, no slider to
          tune and nothing to calibrate. BetterDisplay’s guide to the same
          feature covers three upscaling methods, per-display settings and a
          calibration tool.
        </li>
        <li>
          <strong>It looks after the heat itself.</strong> MaxCandela tracks
          how hard and how long it has been driving the display, eases the
          boost down as the panel warms, switches it off if things get too hot
          and brings it back once they cool —{' '}
          <Link href="/xdr-brightness-measurements/">here is what we measured</Link>{' '}
          while building that. BetterDisplay’s guide says higher output may
          add heat, and advises using the lowest brightness that meets your
          needs.
        </li>
        <li>
          <strong>It is on the Mac App Store.</strong> You buy and restore
          with your Apple Account, and one purchase covers every Mac on it.
          BetterDisplay is not on the Mac App Store; it is sold from its own
          website.
        </li>
        <li>
          <strong>The same $14.99 buys a toolbox.</strong> Keep Awake, a focus
          timer, clipboard tools, Extra Dim and 11 more tools are free with no
          time limit. Pro adds screenshots with markup, a clipboard manager, a
          file shelf, an extra Dock and per-app volume alongside the boost.
        </li>
      </ul>

      <h2>MaxCandela vs BetterDisplay: price and features</h2>
      <p>
        <strong>MaxCandela is the better buy for a brighter screen.</strong>{' '}
        It costs $14.99 instead of $21.99, and the same purchase unlocks 13
        more Pro features you can use every day, about $1 each.
      </p>
      <div className="table-scroll">
        <table>
          <thead>
            <tr>
              <th scope="col"></th>
              <th scope="col" className="ours">MaxCandela</th>
              <th scope="col">BetterDisplay</th>
            </tr>
          </thead>
          <tbody>
            {ROWS.map((row) => (
              <tr key={row.label}>
                <th scope="row">{row.label}</th>
                <td className="ours">{row.ours}</td>
                <td>{row.theirs}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="legal-updated">
        BetterDisplay details are from its own website and GitHub README,
        checked {CHECKED}. Prices are US list prices and can change.
      </p>

      <h2>How MaxCandela brightens the screen</h2>
      <p>
        One method, the same on every supported Mac: a tiny HDR patch in a
        corner of the screen keeps the display in its high-brightness mode,
        and a colour-calibrated lift moves your actual content up into that
        range, so the picture gets brighter without washing out. The{' '}
        <Link href="/how-it-works/">how-it-works guide</Link> explains why
        both halves are needed.
      </p>
      <p>
        If you would rather not open the menu, a single click on the icon, a
        keyboard shortcut or an action in the Shortcuts app can switch it. You
        can also have the boost pause on battery, run only in the apps you
        choose, and leave a second display alone.
      </p>

      <h2>Does MaxCandela replace BetterDisplay?</h2>
      <p>
        For a brighter MacBook Pro screen, yes. It is not a monitor manager:
        MaxCandela does not change resolutions or scaling, create virtual
        screens, or control an external monitor’s own brightness and inputs.
        Its boost works on the built-in display of a 14″ or 16″ MacBook Pro
        with Liquid Retina XDR and on a Pro Display XDR, with macOS 15.6 or
        later.
      </p>
      <p>
        Two cases to check during the trial, because we have not been able to
        confirm them ourselves: the PROLED XDR display, which MaxCandela has
        not been tested on, and MacBook Pros with an M5 Pro or M5 Max chip,
        where a macOS bug reported to Apple stops its colour lift from
        reaching the screen. The <Link href="/support/">support page</Link>{' '}
        has the details.
      </p>

      <h2>Try MaxCandela free for 14 days</h2>
      <p>
        Download it from the Mac App Store, open the ☀️ menu and choose Turn
        Boost On. Everything is unlocked for 14 days, and the free tools stay
        afterwards whether you buy or not. To see the effect before
        installing anything, use the{' '}
        <Link href="/#demo">demo on the home page</Link>: it brightens this
        page only, but if it works on your display, the app will too.
      </p>
      <div className="cta-row">
        <a className="app-store-link" href={APP_STORE_URL} aria-label="Download MaxCandela on the Mac App Store">
          <img
            className="app-store-badge"
            src="/download-on-mac-app-store.svg"
            alt="Download on the Mac App Store"
            width={156}
            height={40}
            loading="lazy"
          />
        </a>
        <Link className="cta cta-secondary" href="/#pricing">
          See what is free and what is Pro
        </Link>
      </div>
      <p>
        More comparisons:{' '}
        <Link href="/vivid-alternative/">MaxCandela vs Vivid</Link> and{' '}
        <Link href="/brightintosh-alternative/">MaxCandela vs BrightIntosh</Link>.
      </p>
      <p className="legal-updated">
        BetterDisplay is a product of Kodeon Software. MaxCandela is not
        affiliated with BetterDisplay or Kodeon Software.
      </p>
    </LegalShell>
  );
}
