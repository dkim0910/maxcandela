import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import BeforeAfter from '@/components/BeforeAfter';
import { articleSchema, updatedLabel } from '@/lib/schema';
import { APP_STORE_URL, DEVELOPER_NAME } from '@/lib/site';

/*
 * Figures on this page, and where they come from (checked 2026-12-14). Re-check
 * them before editing a number.
 *  - 2021 and early-2023 14″/16″ (M1 Pro/Max, M2 Pro/Max): SDR 500 nits; XDR
 *    1,000 sustained full-screen, 1,600 peak (HDR only). support.apple.com
 *    111902 (14-inch, 2021), 111340 (14-inch, 2023).
 *  - Late-2023 M3 Pro/Max: SDR 600 nits. support.apple.com 117736. (The base
 *    M3's own spec page was not checked, so the table names M3 Pro/Max.)
 *  - 2024 and later (M4 121552, M5 125405, M6 148300): SDR "up to 1000 nits
 *    (outdoor)"; same 1,000/1,600 XDR. The outdoor figure needs automatic
 *    brightness: Digital Trends measured 585 nits on an M4 MacBook Pro with it
 *    off; Notebookcheck's M4 reviews give 1,000+ "when the brightness sensor
 *    is activated".
 *  - PROLED XDR (2026): up to 1,000 nits sustained, 2,000 peak, SDR up to
 *    2,000 in very bright surroundings. apple.com/macbook-pro/proled-xdr-display
 *    and Apple's PROLED XDR technical paper. MaxCandela is untested on it.
 *  - "Slightly dim the display on battery": Apple's "Change Battery settings
 *    on a Mac laptop" guide (mchlfc3b7879); under Battery ▸ Options on
 *    macOS 26.
 *  - macOS limiting XDR brightness when hot: support.apple.com 101865.
 *  - "Which apps…" table: every competitor figure is copied from the three
 *    comparison pages (/vivid-alternative/, /brightintosh-alternative/,
 *    /betterdisplay-alternative/), where each one is sourced and dated.
 *    Change it there first, then here — never here alone.
 * All of these sources are linked visibly in the page, not just listed here:
 * "Figures are Apple's specs" with no link was the audit's top trust finding.
 */

const PATH = '/how-it-works/';
const TITLE = 'How to make your MacBook screen brighter than max';
// The <title> carries the safety question too: "is there a way to boost mac
// screen brightness safely?" is one of the queries this page is shown for,
// and Search Console had it at 0% CTR. ≤ 60 characters so it is not cut.
const SEO_TITLE = 'How to make your MacBook screen brighter than max (safely)';
const DESCRIPTION =
  'The slider stops at 500–600 nits indoors, but a 14″/16″ MacBook Pro panel can sustain 1,000. The free settings to check, the apps that work, and the heat.';

// This page's own source file — the thing whose commit dates ARE the article's
// dates. Relative to apps/web, which is `cwd` at build time.
const SOURCE = 'app/how-it-works/page.tsx';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: SEO_TITLE,
  description: DESCRIPTION,
});

// Apple's own pages for every figure in the table and the safety section.
const APPLE = {
  mbp2021: 'https://support.apple.com/en-us/111902',
  mbp2023: 'https://support.apple.com/en-us/111340',
  m3: 'https://support.apple.com/en-us/117736',
  m4: 'https://support.apple.com/en-us/121552',
  m5: 'https://support.apple.com/en-us/125405',
  m6: 'https://support.apple.com/en-us/148300',
  proled: 'https://www.apple.com/macbook-pro/proled-xdr-display/',
  hotLimit: 'https://support.apple.com/en-us/101865',
  battery: 'https://support.apple.com/guide/mac-help/change-battery-settings-mchlfc3b7879/mac',
  autoBrightness: 'https://support.apple.com/guide/mac-help/mchlp2704/mac',
};

const COMPARE_NORMAL = {
  src: '/compare-normal-2480.webp',
  srcSet: '/compare-normal-1240.webp 1240w, /compare-normal-2480.webp 2480w',
};
const COMPARE_BOOSTED = {
  src: '/compare-boosted-2480.webp',
  srcSet: '/compare-boosted-1240.webp 1240w, /compare-boosted-2480.webp 2480w',
};

/** Jump links, in page order — also the order the sections must stay in. */
const SECTIONS = [
  { id: 'how-bright', label: 'How bright is a MacBook Pro screen?' },
  { id: 'why-capped', label: 'Why does macOS cap the brightness?' },
  { id: 'see-it', label: 'How can you see the extra brightness for free?' },
  { id: 'why-not-wallpaper', label: 'Why doesn’t a white wallpaper work?' },
  { id: 'what-works', label: 'What actually works?' },
  { id: 'apps', label: 'Which apps make a Mac brighter than max?' },
  { id: 'heat', label: 'Does it make the Mac hotter?' },
  { id: 'safe', label: 'Is it safe?' },
];

export default function HowItWorksPage() {
  return (
    <LegalShell path={PATH} title={TITLE} crumb="How it works" updated={updatedLabel(SOURCE)}>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{
          __html: JSON.stringify(
            articleSchema({
              path: PATH,
              headline: TITLE,
              description: DESCRIPTION,
              source: SOURCE,
              section: 'Displays',
              keywords: [
                'MacBook Pro brightness',
                'XDR display',
                'EDR headroom',
                'nits',
                'macOS brightness cap',
                'brighter than max',
              ],
            }),
          ),
        }}
      />
      <p className="legal-byline">
        By {DEVELOPER_NAME}, the developer of MaxCandela, tested on a 16″ MacBook Pro (M1 Pro).
        Every figure links to Apple’s own page.
      </p>

      <h2 id="short-answer">The short answer</h2>
      <p>
        On a 14″ or 16″ MacBook Pro from 2021 or later, the brightness slider
        stops at about <strong>500–600 nits</strong> indoors, but the display
        is rated for <strong>1,000 nits sustained</strong> across the whole
        screen and 1,600 nits peak. macOS keeps that extra range for HDR video.
        To use it for everything on screen:
      </p>
      <ol>
        <li>
          <strong>Check two free settings.</strong> On a 2024 or later model,
          turn on <em>Automatically adjust brightness</em> in System Settings
          ▸ Displays (<a href={APPLE.autoBrightness}>Apple’s guide</a>) — in
          bright light the Mac then lets everyday content
          reach up to 1,000 nits by itself. On any MacBook, turn off{' '}
          <em>Slightly dim the display on battery</em> in System Settings ▸
          Battery ▸ Options (<a href={APPLE.battery}>Apple’s guide</a>). More
          causes of a dim screen are in{' '}
          <Link href="/macbook-pro-screen-dim/">why is my MacBook Pro screen
          so dim?</Link>
        </li>
        <li>
          <strong>For everything else — indoors, or on a 2021–2023
          model — use an app that lifts every pixel into the HDR range.</strong>{' '}
          <Link href="/">MaxCandela</Link> (ours, free for 14 days) is one;{' '}
          <a href="#apps">all four that do it are compared below</a>. A white
          wallpaper or a bright overlay does not work —{' '}
          <a href="#why-not-wallpaper">here is why</a>.
        </li>
        <li>
          <strong>Expect more heat and shorter battery life</strong> while the
          extra brightness is on. Done properly it stays within Apple’s own
          rating for the panel — <a href="#safe">is it safe?</a>
        </li>
      </ol>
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
        <Link className="cta cta-secondary" href="/#demo">
          Try the boost in this browser
        </Link>
      </div>
      <p>
        A MacBook Air, a 13″ MacBook Pro, an Intel Mac or an ordinary external
        monitor has no reserve to unlock: on those, the top of the slider
        really is the maximum.
      </p>

      <nav className="legal-toc" aria-label="On this page">
        <p>On this page</p>
        <ul>
          {SECTIONS.map((s) => (
            <li key={s.id}>
              <a href={`#${s.id}`}>{s.label}</a>
            </li>
          ))}
        </ul>
      </nav>

      <h2 id="how-bright">How bright is a MacBook Pro screen?</h2>
      <p>
        Indoors with the slider at the top, everyday content reaches{' '}
        <strong>500 nits</strong> on 2021 and early-2023 models and about{' '}
        <strong>600</strong> on later ones. The same panels show HDR content
        at <strong>1,000 nits sustained and 1,600 peak</strong> — 2,000 peak
        on the 2026 PROLED XDR display. The gap is the brightness you are
        missing.
      </p>
      <div className="table-scroll">
        <table>
          <thead>
            <tr>
              <th scope="col">MacBook Pro 14″/16″</th>
              <th scope="col">Everyday content (slider at max)</th>
              <th scope="col">HDR content</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">
                <a href={APPLE.mbp2021}>2021 (M1 Pro/Max)</a>,{' '}
                <a href={APPLE.mbp2023}>early 2023 (M2 Pro/Max)</a>
              </th>
              <td>500 nits</td>
              <td>1,000 sustained, 1,600 peak</td>
            </tr>
            <tr>
              <th scope="row">
                <a href={APPLE.m3}>Late 2023 (M3 Pro/Max)</a>
              </th>
              <td>600 nits</td>
              <td>1,000 sustained, 1,600 peak</td>
            </tr>
            <tr>
              <th scope="row">
                2024 and later (<a href={APPLE.m4}>M4</a>,{' '}
                <a href={APPLE.m5}>M5</a>, <a href={APPLE.m6}>M6</a>),
                Liquid Retina XDR
              </th>
              <td>
                About 600 indoors; up to 1,000 outdoors with automatic
                brightness on
              </td>
              <td>1,000 sustained, 1,600 peak</td>
            </tr>
            <tr>
              <th scope="row">
                <a href={APPLE.proled}>2026, PROLED XDR</a>
              </th>
              <td>Up to 2,000 in very bright surroundings</td>
              <td>1,000 sustained, 2,000 peak</td>
            </tr>
          </tbody>
        </table>
      </div>
      <p>
        Figures are from Apple’s tech specs, linked in the first column. The
        indoor figure for 2024 and later models is what reviewers measured
        with automatic brightness off —{' '}
        <a href="https://www.digitaltrends.com/computing/apple-macbook-pro-m4-review/">
          Digital Trends
        </a>{' '}
        measured 585 nits on an M4 MacBook Pro. A nit is one candela per
        square meter — and the candela is the unit this site is named after.
      </p>

      <h2 id="why-capped">Why does macOS cap the brightness?</h2>
      <p>
        The Liquid Retina XDR display in a 14″/16″ MacBook Pro is rated for{' '}
        <strong>1,000 nits sustained</strong>, but when you drag the
        brightness slider to maximum indoors, ordinary content — your
        desktop, Safari, Xcode, this page — stops at{' '}
        <strong>500 to 600 nits</strong>.
      </p>
      <p>
        That is not your Mac being tired or throttled. It is a deliberate
        split. macOS enforces one cap on <strong>SDR</strong> (standard dynamic
        range) content, which is everything you normally look at, and keeps the
        remaining backlight in reserve for <strong>HDR</strong> content. Apple
        exposes that reserve to applications as <strong>EDR</strong> — Extended
        Dynamic Range — and it exists so an HDR movie can show a genuinely
        bright highlight without every white window on your screen burning at
        the same level all day. Brightness is power, and power is heat and
        battery drain.
      </p>

      <h2 id="see-it">How can you see the extra brightness for free?</h2>
      <p>
        You do not need any software to prove the headroom is there. Set your
        display brightness to maximum, then play an HDR video — an HDR clip on
        YouTube, or an HDR photo in Photos. Watch the bright parts of the
        video: they will visibly exceed the white of the window frame around
        them. That extra range is the reserve, and it is sitting unused every
        moment you are not watching HDR.
      </p>

      <h2 id="why-not-wallpaper">Why doesn’t a white wallpaper or a bright overlay work?</h2>
      <p>
        The intuitive hack is: put something HDR on screen to wake the extra
        backlight, and everything else gets brighter too. It does not work,
        and we{' '}
        <Link href="/xdr-brightness-measurements/">tested it on real hardware</Link>{' '}
        before building anything.{' '}
        <strong>While HDR content is on screen, macOS raises the backlight and
        simultaneously compensates SDR pixels downward.</strong> The two
        changes cancel out. Your desktop, your apps and your text keep exactly
        the same apparent brightness — the backlight is working harder for no
        visible benefit at all.
      </p>
      <p>
        That is why a hidden HDR video, a white HDR wallpaper, or a bright
        window parked in the corner all achieve nothing except heat. The
        reserve is real, but you cannot reach it by leaving it switched on
        nearby.
      </p>

      <h2 id="what-works">What actually works?</h2>
      <p>
        Because macOS compensates SDR content downward, the only way to get a
        brighter screen is to move <em>your actual content</em> up into the EDR
        range rather than just waking the backlight next to it. That takes two
        things working together:
      </p>
      <ul>
        <li>
          <strong>Keep the display in EDR mode.</strong> Something on screen
          has to be genuine EDR content, or the headroom is not engaged at all.
        </li>
        <li>
          <strong>Scale every SDR pixel up into that headroom.</strong> On
          macOS this is done through the display’s transfer tables — the same
          mechanism your color profile uses.
        </li>
      </ul>
      <p>
        The second step is where quality is won or lost. Those tables hold
        gamma-encoded values, so multiplying them directly overdrives luminance
        and clips color channels — which is exactly why a badly implemented
        boost leaves you with a bright but washed-out, contrast-crushed screen.
        Done properly, the scaling accounts for the encoding and preserves your
        display’s existing ColorSync calibration curves, so you get more
        brightness with your colors intact.
      </p>
      <BeforeAfter
        before={COMPARE_NORMAL}
        after={COMPARE_BOOSTED}
        width={2480}
        height={1604}
        beforeLabel="Now"
        afterLabel="With MaxCandela"
        beforeAlt="MacBook Pro XDR display at the normal macOS brightness cap"
        afterAlt="The same MacBook Pro desktop with MaxCandela’s boost on and its menu open"
        lazy
        sizes="(max-width: 760px) 100vw, 700px"
      />
      <p className="legal-caption">
        Drag the handle to compare. A picture can’t record backlight, so the
        left side is darkened to 55% of the light: 550 nits against 1,000.
      </p>

      <h2 id="apps">Which apps make a Mac brighter than max?</h2>
      <p>
        Four Mac apps use the XDR reserve for everyday content. They differ in
        what they cost, how you can try them and what you get for the money.
      </p>
      <div className="table-scroll">
        <table>
          <thead>
            <tr>
              <th scope="col">App</th>
              <th scope="col">Price</th>
              <th scope="col">Free trial</th>
              <th scope="col">What you get</th>
            </tr>
          </thead>
          <tbody>
            <tr className="ours">
              <th scope="row">MaxCandela (ours)</th>
              <td>$14.99 once or $1.99 a month, Mac App Store</td>
              <td>14 days of everything; 15 tools stay free afterwards</td>
              <td>
                One switch to as bright as macOS allows right now, with its own
                heat guard, plus 28 other menu-bar tools
              </td>
            </tr>
            <tr>
              <th scope="row">
                <Link href="/vivid-alternative/">Vivid</Link>
              </th>
              <td>$14.99 once in the Mac App Store (US)</td>
              <td>Half the screen only, with no time limit</td>
              <td>A brightness app: the brightness keys get an extended range</td>
            </tr>
            <tr>
              <th scope="row">
                <Link href="/brightintosh-alternative/">BrightIntosh</Link>
              </th>
              <td>$1.99 once in the Mac App Store (US)</td>
              <td>3 days</td>
              <td>A brightness app: a slider for how much extra brightness</td>
            </tr>
            <tr>
              <th scope="row">
                <Link href="/betterdisplay-alternative/">BetterDisplay</Link>
              </th>
              <td>$21.99 Pro licence, sold direct</td>
              <td>14 days</td>
              <td>A display-management toolkit; the brightness boost is one part of its Pro licence</td>
            </tr>
          </tbody>
        </table>
      </div>
      <p>
        Competitor details as of December 2026; each name links to our full
        comparison with its sources.
      </p>
      <p>
        MaxCandela is our own app, and we think it is{' '}
        <strong>the best value of the four</strong>. $14.99 unlocks the boost
        and 13 more Pro features, and 15 other tools stay free. Vivid costs
        the same in the Mac App Store for brightness alone, BetterDisplay
        costs $7 more, and BrightIntosh costs less but does only brightness.
      </p>

      <h2 id="heat">Does it make the Mac hotter?</h2>
      <p>
        Yes. A brighter panel is a warmer panel. That is physics, not a bug,
        and any tool that unlocks this brightness makes real heat — you will
        feel it above the keyboard.
      </p>
      <p>
        Worth knowing: macOS’s own thermal reading is a poor guide here. The
        heat a bright backlight makes lands in the <em>panel</em>, and the
        system’s thermal state tracks pressure on the <em>chip</em>. When{' '}
        <Link href="/xdr-brightness-measurements/">we measured it</Link> on a
        16″ MacBook Pro, that reading stayed at “nominal” through a full
        boost. A brightness tool that relies on it alone has, in practice, no
        heat protection of its own. Whatever you use, make sure it tracks how
        hard and how long it has been driving the display and eases off on
        its own.
      </p>

      <h2 id="safe">Is it safe to make your Mac brighter than max?</h2>
      <p>
        Done properly, yes — with two costs you should know about.
      </p>
      <ul>
        <li>
          <strong>It stays inside Apple’s own rating.</strong> These panels
          are rated for 1,000 nits sustained across the full screen. A boost
          that follows the headroom macOS reports, moment to moment, never
          asks the display for more than macOS allows at that instant — and
          macOS lowers that ceiling itself on battery, in heat and as ambient
          light changes.
        </li>
        <li>
          <strong>macOS has its own last line of defence.</strong> If the
          panel gets too hot — a warm room plus very bright content for a long
          time — macOS limits the brightness on its own and shows a warning
          icon in the menu bar. Apple describes this, and what to do about
          it, in{' '}
          <a href={APPLE.hotLimit}>its support article on limited brightness</a>.
        </li>
        <li>
          <strong>Heat and battery are the real costs.</strong> A brighter
          backlight uses more power and warms the area above the keyboard. Use
          a tool that eases off as the panel warms (see above), and expect the
          battery to drain faster while the boost is on.
        </li>
        <li>
          <strong>Nothing is permanent.</strong> The boost changes no
          system setting. Switching it off, or quitting the app, puts the
          display straight back to normal.
        </li>
      </ul>

      <h2 id="maxcandela">How MaxCandela does it</h2>
      <p>
        <Link href="/">MaxCandela</Link> does all of the above from your menu
        bar: it engages EDR, lifts every pixel with the color-preserving
        transform, follows the headroom macOS reports moment to moment, and
        runs its own panel-heat model that eases the boost down as your Mac
        warms and restores it as it cools. Turn Boost On is the first row of
        its ☀️ menu — or set a single click on the icon, a keyboard shortcut
        or a Shortcuts action to do it — and turning it off puts your display
        back exactly where it was.
      </p>
      <p>
        You can{' '}
        <Link href="/#demo">try the same trick in your browser</Link> on this
        site before installing anything. It brightens this page only — the app
        is what brightens every app and window — but if the demo works on your
        display, the app will too.
      </p>
      <p>
        It is free for 14 days from the{' '}
        <a href={APP_STORE_URL}>Mac App Store</a>, then $14.99 once or $1.99 a
        month. It needs a MacBook Pro 14″/16″ (2021 or later) or a Pro Display
        XDR — a MacBook Air or an ordinary external monitor has no headroom to
        unlock. Two cases we have not been able to confirm: the PROLED XDR
        display, and MacBook Pros with an M5 Pro or M5 Max chip, where a macOS
        bug is reported to stop brightness adjustments like this one from
        taking effect — try it free before you buy. More detail on{' '}
        <Link href="/support/">the support page</Link>.
      </p>

      <h2 id="more">More display guides</h2>
      <ul>
        <li>
          <Link href="/xdr-brightness-measurements/">What we measured at full XDR brightness</Link>{' '}
          — heat, macOS’s thermal reading, and why the boost settles instead of
          pulsing.
        </li>
        <li>
          <Link href="/macbook-pro-screen-dim/">Why is my MacBook Pro screen so dim?</Link>{' '}
          — the settings and conditions that hold brightness down.
        </li>
        <li>
          <Link href="/make-mac-screen-darker/">How to make a Mac screen darker than the lowest brightness</Link>{' '}
          — for late nights and dark rooms.
        </li>
      </ul>
    </LegalShell>
  );
}
