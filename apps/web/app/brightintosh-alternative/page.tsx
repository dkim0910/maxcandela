import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { APP_STORE_URL } from '@/lib/site';
import { comparisonSchema } from '@/lib/schema';

const PATH = '/brightintosh-alternative/';
const TITLE = 'MaxCandela vs BrightIntosh for MacBook Pro XDR brightness';
const DESCRIPTION =
  'BrightIntosh is a $1.99 brightness slider; MaxCandela is an XDR brightness boost with heat management and 26 more Mac tools. Price, trial, which to pick.';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: TITLE,
  description: DESCRIPTION,
});

/*
 * Every claim about BrightIntosh below was read on 2026-12-14 from three
 * places:
 *   - its Mac App Store listing, id6452471855 (iTunes lookup API, US: version
 *     v6.0.13 of 2026-12-10, seller Niklas Rousset, price Free,
 *     minimumOsVersion 14.6, and the full description — the three-day trial,
 *     "a single one-time purchase … No subscription", the feature list, the
 *     supported devices, the full-screen video note);
 *   - the same listing's web page, apps.apple.com/us/app/brightintosh/
 *     id6452471855, for the in-app purchase ("Activate BrightIntosh $1.99",
 *     US storefront);
 *   - github.com/niklasr22/BrightIntosh (GPL-3.0; README: "Build it yourself",
 *     the device list with Studio Display XDR marked experimental, and the
 *     known problems — f.lux, HDR videos clipping). Its GitHub releases carry
 *     no downloadable app, so the page does not promise a free binary.
 *
 * Re-check all of them before editing this page, and change CHECKED when you
 * do: a comparison page that misstates a competitor's price is worse than no
 * page. Claims about MaxCandela must match the app (14-day trial, macOS 15.6,
 * $9.99 / $0.99; source public on GitHub under MIT — checked 2026-12-14).
 *
 * Deliberately left out:
 *   - How BrightIntosh brightens the screen. Its README says it uses no
 *     low-level API calls and leaves macOS in control; anything more would be
 *     a guess about their product.
 *   - Rows that would read as "BrightIntosh lacks X" when all we know is that
 *     the pages we read did not mention X (e.g. its own heat handling).
 *   - Ratings: the US listing shows 0, as does ours; nothing to compare.
 */
const CHECKED = 'December 14, 2026';

const ROWS: { label: string; ours: string; theirs: string }[] = [
  {
    label: 'What it is',
    ours: 'An XDR brightness boost you switch on from the menu bar, plus 26 small menu-bar tools',
    theirs: 'A dedicated brightness app: a menu-bar and Control Center switch with a slider for how much extra brightness you get',
  },
  {
    label: 'How you set the brightness',
    ours: 'A switch: on drives the display as bright as it will go right now',
    theirs: 'A slider sets how far the range shifts up; your brightness keys keep working',
  },
  {
    label: 'Price',
    ours: '$9.99 once, or $0.99 a month, in the Mac App Store',
    theirs: '$1.99 once in the Mac App Store (US), no subscription',
  },
  {
    label: 'Free trial',
    ours: '14 days of everything',
    theirs: '3 days',
  },
  {
    label: 'Source code',
    ours: 'Open source (MIT) on GitHub',
    theirs: 'Open source (GPL-3.0) on GitHub',
  },
  {
    label: 'Automation',
    ours: 'Pause on battery, boost only in chosen apps, a global shortcut, Shortcuts actions and a URL scheme',
    theirs: 'Off at low battery, when you unplug, or after a set time; keyboard shortcuts',
  },
  {
    label: 'macOS',
    ours: '15.6 or later',
    theirs: '14.6 or later',
  },
  {
    label: 'Displays the boost supports',
    ours: 'MacBook Pro 14″/16″ with Liquid Retina XDR, Pro Display XDR',
    theirs: 'MacBook Pro from the 2021 M1 to the 2026 M6, including the M5 PROLED models; Pro Display XDR; Studio Display XDR in beta',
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
              competitor: { name: 'BrightIntosh', url: 'https://brightintosh.de' },
            }),
          ),
        }}
      />
      <p>
        BrightIntosh and MaxCandela do the same core thing: they light up the
        brightness a MacBook Pro’s XDR display keeps in reserve for HDR, so
        everyday content can go brighter than macOS normally allows. If you
        are weighing BrightIntosh, or looking for an alternative to it, the
        difference is in price, control and what comes with it.
      </p>
      <p>
        <strong>The short version:</strong> BrightIntosh is the cheapest way
        to get the boost — $1.99 once, with a slider for how bright. MaxCandela costs more, and for that you get a single switch
        with heat management built in, a 14-day trial instead of three, and
        26 other menu-bar tools.
      </p>

      <h2>At a glance</h2>
      <div className="table-scroll">
        <table>
          <thead>
            <tr>
              <th scope="col"></th>
              <th scope="col">MaxCandela</th>
              <th scope="col">BrightIntosh</th>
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
        BrightIntosh details from its Mac App Store listing (version 6.0.13)
        and its GitHub project, checked {CHECKED}. Prices and features change;
        check{' '}
        <a href="https://brightintosh.de" rel="nofollow noopener">
          brightintosh.de
        </a>{' '}
        for the current terms.
      </p>

      <h2>How you control it</h2>
      <p>
        <strong>BrightIntosh</strong> shifts your brightness range upward. A
        slider in the app sets how far, your brightness keys still move
        within the new range, and the boost can be switched from the menu bar
        or Control Center. Its listing adds keyboard shortcuts, launch at
        login, and automations that switch it off when the battery runs low,
        when you unplug the charger or after a set time.
      </p>
      <p>
        <strong>MaxCandela</strong> skips the slider. Turn Boost On, the
        first row of its ☀️ menu, takes the display to the brightest level
        macOS allows right now, and the boost keeps tracking that level as it
        changes with heat, battery and ambient light — so it never asks for
        more than macOS will give. A single click on the icon, a keyboard
        shortcut or a Shortcuts action can switch it instead, if you set one
        up. The <Link href="/how-it-works/">how-it-works guide</Link> explains
        why the colours stay accurate.
      </p>

      <h2>Heat and battery</h2>
      <p>
        A brighter screen uses more power and makes more heat. BrightIntosh’s
        README says it leaves macOS in full control of the display, and its
        automations can turn the boost off on battery or after a while.
      </p>
      <p>
        MaxCandela does not leave the heat to macOS alone. When we measured
        a full boost on a 16″ MacBook Pro, macOS’s thermal reading never left
        “nominal” — it watches the chip, and the heat was in the panel (
        <Link href="/xdr-brightness-measurements/">the measurements</Link>).
        So MaxCandela keeps its own estimate of how warm the panel is getting,
        lowers the boost as that rises, and steps aside completely if the
        Mac itself runs hot. Your setting is kept, so the boost comes back on
        its own once things cool.
      </p>

      <h2>Choose BrightIntosh if…</h2>
      <ul>
        <li>you want the boost and nothing else, for the lowest price;</li>
        <li>you want to set how much extra brightness you get with a slider;</li>
        <li>you want a switch in Control Center;</li>
        <li>you use a Studio Display XDR, which it supports in beta;</li>
        <li>your Mac runs macOS 14.6 to 15.5.</li>
      </ul>

      <h2>Choose MaxCandela if…</h2>
      <ul>
        <li>you would rather not pick a level: on means as bright as the display allows right now;</li>
        <li>you want the boost to look after the display’s temperature itself;</li>
        <li>you want two weeks, not three days, to decide;</li>
        <li>you want the boost only in certain apps;</li>
        <li>
          you would use more than the boost: Keep Awake, a focus timer,
          clipboard text tools and Extra Dim come free, and Pro adds a file
          shelf, per-app volume, text capture from the screen and more.
        </li>
      </ul>

      <h2>Newer MacBook Pros</h2>
      <p>
        BrightIntosh’s listing names every MacBook Pro generation through the
        2026 M6, including the M5 PROLED models. MaxCandela has not been
        tested on the PROLED XDR display, and on MacBook Pros with an M5 Pro or
        M5 Max chip a macOS bug reported to Apple stops its colour lift from
        reaching the screen. We have not been able to confirm that ourselves,
        so the <Link href="/support/">support page</Link> asks you to check
        during the free trial before buying.
      </p>

      <h2>Try both</h2>
      <p>
        Both cost nothing to try, so the best test is your own screen. You can
        also try MaxCandela’s boost in this browser first, on the{' '}
        <Link href="/#demo">home page demo</Link>, then{' '}
        <a href={APP_STORE_URL}>download it free from the Mac App Store</a>.
        Comparing other apps? See{' '}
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
