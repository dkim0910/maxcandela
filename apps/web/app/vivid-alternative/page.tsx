import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { APP_STORE_URL } from '@/lib/site';
import { comparisonSchema } from '@/lib/schema';

const PATH = '/vivid-alternative/';
const TITLE = 'MaxCandela vs Vivid for MacBook Pro XDR brightness';
const DESCRIPTION =
  'Vivid stretches your brightness keys past the usual max; MaxCandela is an XDR boost switch with heat management and 26 more tools. Price, trial, which to pick.';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: TITLE,
  description: DESCRIPTION,
});

/*
 * Every claim about Vivid below was read on 2026-12-04 from three places:
 *   - its Mac App Store listing, id6443470555 (iTunes lookup API: version
 *     2.19, seller Lumen Digital Ltd., minimumOsVersion 13.5, and the full
 *     description text — features, supported/unsupported displays, the
 *     Splitscreen trial, Battery Automation, the safety paragraph);
 *   - the same listing's web page, apps.apple.com/us/app/…/id6443470555, for
 *     the in-app purchase price ("Vivid License $14.99", US storefront);
 *   - getvivid.app (home page: Gumroad prices €10 / €40 for 5 devices / €60
 *     for 10, "included in Setapp", the FAQ answer on display temperature,
 *     and "including M5 Pro and M5 Max").
 *
 * Re-check all of them before editing this page, and change CHECKED when you
 * do: a comparison page that misstates a competitor's price is worse than no
 * page. Claims about MaxCandela must match the app (14-day trial, macOS 15.6,
 * $9.99 / $0.99) — like /betterdisplay-alternative/, this page describes the
 * 2.x release, which the store did not yet carry when it was written.
 *
 * Deliberately left out:
 *   - Studio Display XDR and the 13″ M1 MacBook Pro: Vivid's website and its
 *     App Store listing contradict each other on both, so we state neither.
 *   - How Vivid brightens the screen beyond "standard Apple APIs": neither
 *     source says, and guessing would be a claim about their product.
 *   - Rows that would read as "Vivid lacks X" when all we know is that the
 *     pages we read did not mention X (e.g. its own heat handling).
 *   - Ratings: both listings show 0 in the US storefront; nothing to compare.
 */
const CHECKED = 'December 4, 2026';

const ROWS: { label: string; ours: string; theirs: string }[] = [
  {
    label: 'What it is',
    ours: 'An XDR brightness boost you switch on from the menu bar, plus 26 small menu-bar tools',
    theirs:
      'A dedicated brightness app: your brightness keys go past the usual maximum, with battery automation, active-window-only brightening and external-monitor brightness control',
  },
  {
    label: 'How you set the brightness',
    ours: 'A switch: on drives the display as bright as it will go right now',
    theirs: 'Your normal brightness keys, with twice the range',
  },
  {
    label: 'Price',
    ours: '$9.99 once, or $0.99 a month, in the Mac App Store',
    theirs:
      '$14.99 once in the Mac App Store (US); €10 direct, €40 for 5 devices, €60 for 10; included in Setapp',
  },
  {
    label: 'Free trial',
    ours: '14 days of everything, full screen',
    theirs: 'Splitscreen Mode: half the screen gets the boost, free with no time limit',
  },
  {
    label: 'Where you buy it',
    ours: 'Mac App Store — buy and restore with your Apple Account',
    theirs: 'Mac App Store, getvivid.app (through Gumroad), or Setapp',
  },
  {
    label: 'macOS',
    ours: '15.6 or later',
    theirs: '13.5 or later',
  },
  {
    label: 'Displays the boost supports',
    ours: 'MacBook Pro 14″/16″ with Liquid Retina XDR, Pro Display XDR',
    theirs: 'M-series MacBook Pro 14″/16″, including M5 Pro and M5 Max; Pro Display XDR',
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
              competitor: { name: 'Vivid', url: 'https://www.getvivid.app/' },
            }),
          ),
        }}
      />
      <p>
        Vivid and MaxCandela do the same core thing: they light up the
        brightness a MacBook Pro’s XDR display keeps in reserve for HDR, so
        everyday content can go brighter than macOS normally allows. If you
        are weighing Vivid, or looking for an alternative to it, the
        difference is in how you control the boost and what comes with it.
      </p>
      <p>
        <strong>The short version:</strong> Vivid is a brightness app with
        more brightness controls, and you can try half of it free for as long
        as you like. MaxCandela is a single switch with heat management built
        in, costs less in the Mac App Store, and comes with 26 other
        menu-bar tools.
      </p>

      <h2>At a glance</h2>
      <div className="table-scroll">
        <table>
          <thead>
            <tr>
              <th scope="col"></th>
              <th scope="col">MaxCandela</th>
              <th scope="col">Vivid</th>
            </tr>
          </thead>
          <tbody>
            {ROWS.map((row) => (
              <tr key={row.label}>
                <th scope="row">{row.label}</th>
                <td>{row.ours}</td>
                <td>{row.theirs}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="legal-updated">
        Vivid details from its Mac App Store listing (version 2.19) and
        website, checked {CHECKED}. Prices and features change; check{' '}
        <a href="https://www.getvivid.app/" rel="nofollow noopener">
          getvivid.app
        </a>{' '}
        for the current terms.
      </p>

      <h2>How you control it</h2>
      <p>
        <strong>Vivid</strong> works through the keys you already use. With it
        on, the brightness keys keep going past the usual maximum, so you
        choose how bright the screen gets. Its listing adds custom shortcuts
        to toggle and adjust it, a Shortcuts app integration, an option to
        brighten only the active window, an Eclipse Mode for finer control at
        low brightness, and brightness syncing for external monitors.
      </p>
      <p>
        <strong>MaxCandela</strong> leaves your brightness keys alone. It is
        on or off: Turn Boost On, the first row of its ☀️ menu, takes the
        display to the top of the range macOS allows at that moment, and it
        keeps following that limit as it moves. If you would rather not open
        the menu, a single click on the icon, a keyboard shortcut or a
        Shortcuts action can do the same. So where Vivid gives you more range
        on the keys you already use, MaxCandela gives you the top of the
        range without a level to choose. The{' '}
        <Link href="/how-it-works/">how-it-works guide</Link> explains why the
        colours stay accurate.
      </p>

      <h2>Heat and battery</h2>
      <p>
        A brighter screen uses more power and makes more heat. Vivid’s FAQ
        says the display runs warmer in a hot environment and that macOS
        limits the maximum brightness if necessary; its Battery Automation
        can switch Vivid off by power source or battery level.
      </p>
      <p>
        MaxCandela can pause on battery too, and it treats heat as its own
        job rather than leaving it to macOS: in our tests macOS’s thermal
        reading stayed at “nominal” through a full boost, because the heat
        lands in the panel and that reading watches the chip (
        <Link href="/xdr-brightness-measurements/">what we measured</Link>).
        So it models how hard and how long it has been driving the display,
        lowers the boost as the panel warms, and switches it off if things
        get too hot — then brings it back as they cool.
      </p>

      <h2>Choose Vivid if…</h2>
      <ul>
        <li>you want to pick the brightness level with your brightness keys, not just switch it on;</li>
        <li>you want an open-ended free trial, even if it covers half the screen;</li>
        <li>you have an M5 Pro or M5 Max MacBook Pro (see the caveat below);</li>
        <li>you want to brighten only the active window, or control external monitors’ brightness;</li>
        <li>you are buying for a team, would rather buy outside the App Store, or already pay for Setapp;</li>
        <li>your Mac runs a macOS older than 15.6.</li>
      </ul>

      <h2>Choose MaxCandela if…</h2>
      <ul>
        <li>you want full brightness without choosing a level each time;</li>
        <li>you would rather pay $9.99 once (or $0.99 a month) than $14.99 in the Mac App Store;</li>
        <li>you want the boost to look after the display’s temperature itself;</li>
        <li>you want to try the whole screen, not half of it, before you buy;</li>
        <li>
          a brightness app alone feels like a lot to pay for: MaxCandela’s 13
          everyday tools and Extra Dim are free to keep, and the same Pro
          unlock that buys the boost adds screenshots with markup, a
          clipboard manager and per-app volume.
        </li>
      </ul>

      <h2>One caveat for M5 Pro and M5 Max MacBook Pros</h2>
      <p>
        On MacBook Pros with an M5 Pro or M5 Max chip, a macOS bug reported to
        Apple stops MaxCandela’s colour lift from reaching the screen. We have
        not been able to confirm it ourselves, so the{' '}
        <Link href="/support/">support page</Link> asks you to check during the
        free trial before buying. Vivid’s website lists M5 Pro and M5 Max as
        supported.
      </p>

      <h2>Try both</h2>
      <p>
        Both cost nothing to try, so the best test is your own screen. You can
        also try MaxCandela’s boost in this browser first, on the{' '}
        <Link href="/#demo">home page demo</Link>, then{' '}
        <a href={APP_STORE_URL}>download it free from the Mac App Store</a>.
        Comparing other apps? See{' '}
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
