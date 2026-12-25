import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { APP_STORE_URL, DEVELOPER_NAME } from '@/lib/site';
import { comparisonSchema } from '@/lib/schema';

const PATH = '/brightintosh-alternative/';
// The h1 says what the reader gains; the <title> carries the query
// ("brightintosh alternative") and stays ≤ 60 characters so it is not cut.
const TITLE = 'MaxCandela vs BrightIntosh: a heat guard, a longer trial and 29 more tools';
const SEO_TITLE = 'BrightIntosh alternative for XDR brightness — MaxCandela';
const DESCRIPTION =
  'MaxCandela is a BrightIntosh alternative for MacBook Pro XDR brightness: 14 days free instead of 3, its own heat protection and 29 more Mac tools.';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: SEO_TITLE,
  description: DESCRIPTION,
});

/*
 * This page sells MaxCandela (Daniel, 2026-12-19: the first version read as
 * an advert for the other app — it opened with "BrightIntosh is the cheapest
 * way to get the boost"). So: no "Choose BrightIntosh if…" list, no link to
 * their site, no "try both", no tour of their features. A fact about
 * BrightIntosh appears only where it is being compared with ours — and it
 * still has to be true.
 *
 * BrightIntosh costs less ($1.99 against $14.99) and the page does not hide
 * it: the price is in the table and in the list above it, next to what each
 * price buys. A comparison that left the price out would not be believed.
 *
 * Every claim about BrightIntosh below was read on 2026-12-23 from three
 * places:
 *   - its Mac App Store listing, id6452471855 (iTunes lookup API, US: version
 *     6.0.15 of 2026-12-22, seller Niklas Rousset, and the description — "Try
 *     it free for three days. After that, a single one-time purchase unlocks
 *     BrightIntosh for good", the slider, the automations, keyboard
 *     shortcuts, "Open source");
 *   - the same listing's web page, apps.apple.com/us/app/brightintosh/
 *     id6452471855, for the in-app purchase ("Activate BrightIntosh $1.99",
 *     US storefront);
 *   - github.com/niklasr22/BrightIntosh (LICENSE: GPL-3.0; README: "your OS
 *     is in full control over the display").
 * Earlier checks: 2026-12-14 (6.0.13) and 2026-12-19 (6.0.14); only the
 * version has changed.
 *
 * Re-check all of them before editing this page, and change CHECKED when you
 * do: a comparison page that misstates a competitor's price is worse than no
 * page. Claims about MaxCandela must match the app and the home page (30
 * tools, 16 free, 12 Pro tools plus the boost and Warmth; 14-day trial;
 * $14.99 / $1.99; macOS 15.6; source public on GitHub under MIT).
 *
 * Deliberately left out: whether BrightIntosh has heat handling of its own
 * (its pages only say what is quoted here), how it brightens the screen, and
 * its supported-device list.
 */
const CHECKED = 'December 23, 2026';

const ROWS: { label: string; ours: string; theirs: string }[] = [
  {
    label: 'Price in the Mac App Store (US)',
    ours: '$14.99 once, or $1.99 a month',
    theirs: '$1.99 once',
  },
  {
    label: 'What the price buys',
    ours: 'The boost, Warmth and 12 Pro tools: screenshots with markup, a clipboard manager, per-app volume and more',
    theirs: 'The brightness boost',
  },
  {
    label: 'Free trial',
    ours: '14 days of everything',
    theirs: '3 days',
  },
  {
    label: 'Free after the trial',
    ours: '16 tools, Extra Dim included, with no time limit',
    theirs: 'The one-time purchase is required',
  },
  {
    label: 'Heat',
    ours: 'Its own estimate of the panel’s heat: lowers the boost, switches it off if the Mac runs hot, brings it back when cool',
    theirs: 'Its README: macOS stays in full control of the display. Automations can switch it off on battery or after a set time',
  },
  {
    label: 'Automation',
    ours: 'Pause on battery, boost only in chosen apps, a global shortcut, Shortcuts actions and a URL scheme',
    theirs: 'Off at low battery, when you unplug, or after a set time; keyboard shortcuts',
  },
  {
    label: 'How you set it',
    ours: 'One switch: on is as bright as the display will go right now',
    theirs: 'A slider for how much extra brightness',
  },
  {
    label: 'Source code',
    ours: 'Open source (MIT)',
    theirs: 'Open source (GPL-3.0)',
  },
];

export default function BrightIntoshAlternativePage() {
  return (
    <LegalShell path={PATH} title={TITLE} crumb="vs BrightIntosh" updated={CHECKED}>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{
          __html: JSON.stringify(
            comparisonSchema({
              path: PATH,
              name: TITLE,
              description: DESCRIPTION,
              source: 'app/brightintosh-alternative/page.tsx',
              competitor: 'BrightIntosh',
            }),
          ),
        }}
      />
      <p className="legal-byline">By {DEVELOPER_NAME}, the developer of MaxCandela.</p>
      <p>
        MaxCandela is a BrightIntosh alternative for people who want more
        than a brightness slider. It lights up the same reserve a MacBook
        Pro’s XDR display keeps for HDR, protects the panel from heat on its
        own, and gives you{' '}
        <strong>14 days to try it instead of three</strong>. The boost is one
        of 30 menu-bar tools, and 16 of them are free with no time limit.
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

      <h2>Why pick MaxCandela over BrightIntosh</h2>
      <ul>
        <li>
          <strong>$14.99 buys a toolbox, not one feature.</strong>{' '}
          BrightIntosh is $1.99 for the brightness boost. MaxCandela Pro is
          $14.99 once, or $1.99 a month, and covers the boost, Warmth and 12
          Pro tools: screenshots with markup, a clipboard manager, a file
          shelf, an extra Dock, per-app volume and more.
        </li>
        <li>
          <strong>Two weeks to decide, not three days.</strong> MaxCandela’s
          free trial is 14 days of everything. BrightIntosh’s is three days.
        </li>
        <li>
          <strong>It protects the display from heat itself.</strong> When we
          measured a full boost on a 16″ MacBook Pro, macOS’s thermal reading
          never left “nominal”: it watches the chip, and the heat was in the
          panel (<Link href="/xdr-brightness-measurements/">the measurements</Link>).
          So MaxCandela keeps its own estimate of how warm the panel is
          getting, lowers the boost as that rises, and steps aside completely
          if the Mac itself runs hot. Your setting is kept, so the boost comes
          back on its own once things cool. BrightIntosh’s README says it
          leaves macOS in full control of the display.
        </li>
        <li>
          <strong>The boost goes where you work.</strong> Run it only in the
          apps you choose, pause it on battery, and leave a second display
          alone. Shortcuts actions and a URL scheme let your own automations
          switch it.
        </li>
        <li>
          <strong>It stays useful without paying.</strong> After the trial,
          16 tools remain free with no time limit: Extra Dim, Keep Awake, a
          focus timer and clipboard tools among them. BrightIntosh needs its
          purchase once the three days are up.
        </li>
        <li>
          <strong>No level to pick.</strong> Turn Boost On takes the display
          to the brightest level macOS allows right now, and keeps tracking
          that level as it changes with heat, battery and ambient light, so
          it never asks for more than macOS will give.
        </li>
      </ul>

      <h2>MaxCandela vs BrightIntosh: price and features</h2>
      <p>
        <strong>MaxCandela gives you more for your money.</strong>{' '}
        BrightIntosh costs $1.99 and does one job. $14.99 for MaxCandela
        unlocks 14 Pro features, the boost among them, for about $1 each, and
        16 more tools are free.
      </p>
      <div className="table-scroll">
        <table>
          <thead>
            <tr>
              <th scope="col"></th>
              <th scope="col" className="ours">MaxCandela</th>
              <th scope="col">BrightIntosh</th>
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
        BrightIntosh details are from its Mac App Store listing (version
        6.0.15) and its GitHub project, checked {CHECKED}. Prices are from the
        US store and can change.
      </p>

      <h2>What comes with the boost</h2>
      <p>
        MaxCandela is a menu-bar toolbox, and the brightness boost is one row
        in it. Free, for as long as you like: Keep Awake, a timer, focus
        sessions, break reminders, clipboard text tools, a scratchpad, a
        colour picker, a currency converter, world clocks, a month calendar and Extra Dim, which
        takes the screen below the lowest brightness step. Pro adds the
        tools people usually buy one at a time, such as a screenshot editor,
        a clipboard manager and per-app volume.{' '}
        <Link href="/#tools">See all 30 tools</Link>.
      </p>

      <h2>Does MaxCandela replace BrightIntosh?</h2>
      <p>
        For a brighter screen, yes. The boost is on or off by design, so
        there is no slider for how much, and you switch it from the menu bar,
        a click on the icon, a keyboard shortcut or the Shortcuts app. It
        works on the built-in display of a 14″ or 16″ MacBook Pro with Liquid
        Retina XDR and on a Pro Display XDR, and needs macOS 15.6 or later.
      </p>
      <p>
        MaxCandela has not been tested on the PROLED XDR display, and on
        MacBook Pros with an M5 Pro or M5 Max chip a macOS bug reported to
        Apple stops its colour lift from reaching the screen. We have not
        been able to confirm that ourselves, so the{' '}
        <Link href="/support/">support page</Link> asks you to check during
        the free trial before buying.
      </p>

      <h2>Try MaxCandela free for 14 days</h2>
      <p>
        Two weeks is long enough to use it in the places a dim screen
        actually bothers you. Download it from the Mac App Store, open the ☀️
        menu and choose Turn Boost On. Or see the effect first in the{' '}
        <Link href="/#demo">demo on the home page</Link>, which needs no
        install.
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
        <Link href="/betterdisplay-alternative/">MaxCandela vs BetterDisplay</Link>.
      </p>
      <p className="legal-updated">
        BrightIntosh is developed by Niklas Rousset. MaxCandela is not
        affiliated with BrightIntosh or its developer.
      </p>
    </LegalShell>
  );
}
