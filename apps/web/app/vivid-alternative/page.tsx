import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { APP_STORE_URL, DEVELOPER_NAME } from '@/lib/site';
import { comparisonSchema } from '@/lib/schema';

const PATH = '/vivid-alternative/';
// The h1 says what the reader gains; the <title> carries the query ("vivid
// alternative") and stays ≤ 60 characters so it is not cut.
const TITLE = 'MaxCandela vs Vivid: the same App Store price, 28 more tools';
const SEO_TITLE = 'Vivid alternative for XDR brightness — MaxCandela';
const DESCRIPTION =
  'MaxCandela is a Vivid alternative for MacBook Pro XDR brightness: 14 days free on the whole screen, its own heat protection, $14.99 once and 28 more Mac tools.';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: SEO_TITLE,
  description: DESCRIPTION,
});

/*
 * This page sells MaxCandela (Daniel, 2026-12-19: the first version read as
 * an advert for the other app). So: no "Choose Vivid if…" list, no link to
 * their site, no "try both", no tour of their features. A fact about Vivid
 * appears only where it is being compared with ours — and it still has to be
 * true. What MaxCandela does differently on purpose (no level, no
 * active-window mode) is said once, under "Does MaxCandela replace Vivid?".
 *
 * Every claim about Vivid below was read on 2026-12-23 from three places:
 *   - its Mac App Store listing, id6443470555 (iTunes lookup API: version
 *     2.19, seller Lumen Digital Ltd., and the description — Splitscreen Mode
 *     "one half of your screen gets the extra brightness and the other half
 *     stays as macOS left it", "free for as long as you like", "Unlock the
 *     whole screen with a single in-app purchase", the brightness keys with
 *     "twice the range", Battery Automation, the active-window option);
 *   - the same listing's web page, apps.apple.com/us/app/id6443470555, for
 *     the in-app purchase price ("Vivid License $14.99", US storefront);
 *   - getvivid.app (home page: €10 for personal devices, and the FAQ: "macOS
 *     will limit the max brightness if necessary").
 * Earlier checks: 2026-12-04 and 2026-12-19, nothing changed since.
 *
 * Re-check all of them before editing this page, and change CHECKED when you
 * do: a comparison page that misstates a competitor's price is worse than no
 * page. Claims about MaxCandela must match the app and the home page (29
 * tools, 15 free; 14-day trial; $14.99 / $1.99; macOS 15.6).
 *
 * The price claim is scoped to the Mac App Store on purpose: Vivid is €10 on
 * its own website, so less than ours there. The table says so. Since our price
 * went to $14.99 the two cost the same in the store: never write "cheaper".
 *
 * Deliberately left out: whether Vivid has heat handling of its own (its
 * pages only say what is quoted here), how it brightens the screen, and its
 * supported-display list, which its website and its listing disagree on.
 */
const CHECKED = 'December 23, 2026';

const ROWS: { label: string; ours: string; theirs: string }[] = [
  {
    label: 'Price in the Mac App Store (US)',
    ours: '$14.99 once, or $1.99 a month',
    theirs: '$14.99 once; €10 on its own website',
  },
  {
    label: 'What the price buys',
    ours: 'The boost, Warmth and 12 Pro tools: screenshots with markup, a clipboard manager, per-app volume and more',
    theirs: 'The brightness boost on the whole screen, with its controls',
  },
  {
    label: 'Free to try',
    ours: '14 days of everything, on the whole screen; 15 tools stay free afterwards',
    theirs: 'Half the screen (Splitscreen Mode), with no time limit',
  },
  {
    label: 'Heat',
    ours: 'Its own model of the panel’s heat: eases the boost, switches it off if it gets too hot, brings it back when cool',
    theirs: 'Its FAQ: “macOS will limit the max brightness if necessary”. Battery Automation can switch it off on battery',
  },
  {
    label: 'How you set it',
    ours: 'One switch: on is as bright as the display will go right now',
    theirs: 'The brightness keys, with an extended range',
  },
];

export default function VividAlternativePage() {
  return (
    <LegalShell path={PATH} title={TITLE} crumb="vs Vivid" updated={CHECKED}>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{
          __html: JSON.stringify(
            comparisonSchema({
              path: PATH,
              name: TITLE,
              description: DESCRIPTION,
              source: 'app/vivid-alternative/page.tsx',
              competitor: 'Vivid',
            }),
          ),
        }}
      />
      <p className="legal-byline">By {DEVELOPER_NAME}, the developer of MaxCandela.</p>
      <p>
        MaxCandela is an alternative to Vivid for a MacBook Pro screen that
        goes brighter than macOS normally allows. It lights up the same
        reserve the XDR display keeps for HDR, and you can try it on{' '}
        <strong>the whole screen for 14 days</strong>. It has heat protection
        of its own, costs $14.99 once in the Mac App Store, and comes with 28
        other menu-bar tools, 15 of them free with no time limit.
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

      <h2>Why pick MaxCandela over Vivid</h2>
      <ul>
        <li>
          <strong>The same App Store price buys you more.</strong> MaxCandela
          Pro is $14.99 once, or $1.99 a month, and unlocks the boost, Warmth
          and 12 Pro tools. The Vivid licence is also $14.99 in the US store,
          for brightness alone. One MaxCandela purchase covers every Mac on
          your Apple Account.
        </li>
        <li>
          <strong>You try the whole screen, not half of it.</strong>{' '}
          MaxCandela’s trial is 14 days of everything, full screen. Vivid’s
          free mode, Splitscreen, brightens one half of the screen and leaves
          the other half as it was until you buy its licence.
        </li>
        <li>
          <strong>It has heat protection of its own.</strong> When we measured
          a full boost, macOS’s thermal reading stayed at “nominal”
          throughout: it watches the chip, and the heat lands in the panel (
          <Link href="/xdr-brightness-measurements/">what we measured</Link>).
          So MaxCandela models how hard and how long it has been driving the
          display, lowers the boost as the panel warms, switches it off if
          things get too hot and brings it back as they cool. Vivid’s FAQ
          says macOS will limit the maximum brightness if necessary.
        </li>
        <li>
          <strong>One switch, no level to manage.</strong> Turn Boost On, the
          first row of the ☀️ menu, takes the display to the top of the range
          macOS allows at that moment and keeps following that limit as it
          moves. Your brightness keys stay exactly as they are.
        </li>
        <li>
          <strong>The boost is one tool of 29.</strong> Keep Awake, a focus
          timer, clipboard tools, Extra Dim and 11 more are free to keep. The
          same Pro unlock that buys the boost adds screenshots with markup, a
          clipboard manager, a file shelf and per-app volume.
        </li>
      </ul>

      <h2>MaxCandela vs Vivid: price and features</h2>
      <p>
        <strong>MaxCandela is the better buy in the Mac App Store.</strong>{' '}
        Both cost $14.99. Vivid makes the screen brighter; MaxCandela does
        that and gives you 13 more Pro features for the same money, about $1
        each.
      </p>
      <div className="table-scroll">
        <table>
          <thead>
            <tr>
              <th scope="col"></th>
              <th scope="col" className="ours">MaxCandela</th>
              <th scope="col">Vivid</th>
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
        Vivid details are from its Mac App Store listing (version 2.19) and
        its website, checked {CHECKED}. Prices can change.
      </p>

      <h2>It fits around your day</h2>
      <p>
        The boost does not have to be all or nothing. MaxCandela can pause it
        on battery, run it only in the apps you choose, and leave a second
        display alone. If you would rather not open the menu, a single click
        on the icon, a keyboard shortcut or a Shortcuts action switches it.
        Colours stay accurate while it is on; the{' '}
        <Link href="/how-it-works/">how-it-works guide</Link> explains why.
      </p>

      <h2>Does MaxCandela replace Vivid?</h2>
      <p>
        For making the screen brighter, yes. Two things are different on
        purpose: the boost is on or off, with no level to set, and it
        brightens the whole screen, not one window. It works on the built-in
        display of a 14″ or 16″ MacBook Pro with Liquid Retina XDR and on a
        Pro Display XDR, and needs macOS 15.6 or later.
      </p>
      <p>
        Before you buy, use the trial if you have a PROLED XDR display, which
        MaxCandela has not been tested on, or a MacBook Pro with an M5 Pro or
        M5 Max chip: a macOS bug reported to Apple stops its colour lift from
        reaching the screen there, and we have not been able to confirm it
        ourselves. Details are on the <Link href="/support/">support page</Link>.
      </p>

      <h2>Try MaxCandela free for 14 days</h2>
      <p>
        It is a free download from the Mac App Store, and the trial covers
        everything on the whole screen. Open the ☀️ menu, choose Turn Boost
        On, and judge it on your own display. You can also see the effect
        first, without installing anything, in the{' '}
        <Link href="/#demo">demo on the home page</Link>.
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
        <Link href="/betterdisplay-alternative/">MaxCandela vs BetterDisplay</Link> and{' '}
        <Link href="/brightintosh-alternative/">MaxCandela vs BrightIntosh</Link>.
      </p>
      <p className="legal-updated">
        Vivid is sold by Lumen Digital Ltd. MaxCandela is not affiliated with
        Vivid or Lumen Digital.
      </p>
    </LegalShell>
  );
}
