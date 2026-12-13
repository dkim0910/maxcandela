import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { articleSchema, updatedLabel } from '@/lib/schema';
import { GITHUB_URL } from '@/lib/site';

/*
 * Every number on this page is a measurement recorded in the repository's
 * CLAUDE.md ("Thermal handling", "Beyond the boost", "Smoke test of 2.1.6"),
 * taken on the developer's 16″ MacBook Pro with an M1 Pro chip:
 *   - SDR compensation and table values > 1.0: hardware-verified July 2026.
 *   - Thermal axis (pmset, thermalmonitord logs, thermalState, AppleCLCD2,
 *     headroom 4.000 for 28 min, battery sensor 30.23 → 30.22 °C in 20 min):
 *     2026-07-27.
 *   - Stepped ceiling pulsing every ~25 min; proportional ceiling settling at
 *     gain 1.6196 vs 1.620 predicted, steady 3 min, zero cut-outs — run with
 *     the heat model's time constant shortened to make it visible in minutes.
 *   - Extra Dim 0.6 → table 0.7928: 2026-11-22. Boost 4.0× → 1.8779 and back
 *     to 1.0000: 2026-12-13 on macOS 26.6.2.
 * Do not add a figure that is not written down there first, and keep "what we
 * have not measured" honest when anything new is tested.
 */

const PATH = '/xdr-brightness-measurements/';
const TITLE = 'What we measured at full XDR brightness on a MacBook Pro';
const SEO_TITLE = 'MacBook Pro at full XDR brightness: heat and safety tests';
const DESCRIPTION =
  'Test logs from a 16″ MacBook Pro (M1 Pro) running brighter than max: what macOS’s thermal reading did, where the heat went, and the colour maths.';
const SOURCE = 'app/xdr-brightness-measurements/page.tsx';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: SEO_TITLE,
  description: DESCRIPTION,
});

export default function MeasurementsPage() {
  return (
    <LegalShell path={PATH} title={TITLE} crumb="Measurements" updated={updatedLabel(SOURCE)}>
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
                'MacBook Pro XDR brightness',
                'EDR headroom',
                'display heat',
                'thermal state',
                'brighter than max',
              ],
            }),
          ),
        }}
      />
      <p className="legal-byline">
        By the developer of MaxCandela. All tests on one 16″ MacBook Pro with
        an M1 Pro chip, July to December 2026.
      </p>
      <p>
        MaxCandela unlocks the brightness a MacBook Pro’s XDR display keeps in
        reserve for HDR. Before and while building it, we measured what
        actually happens when you run that panel brighter than the macOS
        slider allows — what brightens, what does not, where the heat goes
        and what macOS notices. This is one machine, not a lab study. But the
        numbers are real, and every one of them changed how the app works.
      </p>

      <h2 id="short-version">The short version</h2>
      <ul>
        <li>
          <strong>HDR on screen does not brighten anything else.</strong>{' '}
          macOS raises the backlight and dims ordinary content by the same
          amount, so nothing visibly changes.
        </li>
        <li>
          <strong>Lifting the pixels does work</strong> — macOS accepts
          display tables above the normal maximum — but only with the right
          colour maths.
        </li>
        <li>
          <strong>macOS’s thermal reading did not react to panel heat.</strong>{' '}
          It stayed at “nominal” through a full boost.
        </li>
        <li>
          <strong>A fixed heat cut-out made the boost pulse</strong> every 25
          minutes or so. Easing the boost gradually made it settle instead.
        </li>
      </ul>

      <h2 id="hdr-does-not-help">Does HDR content on screen brighten the rest?</h2>
      <p>
        No. The first thing we tried was the obvious one: put a small HDR
        video on screen to wake the reserve, and hope everything else came up
        with it. The backlight did rise — and nothing looked any brighter.
        While HDR content is showing, macOS lowers ordinary (SDR) content by
        the amount the backlight went up, so the two cancel out. A hidden HDR
        video, a white HDR wallpaper or a bright window in a corner only make
        heat.
      </p>

      <h2 id="tables">Can you push the display past its normal maximum?</h2>
      <p>
        Yes. A Mac’s display has transfer tables — the curves your colour
        profile uses — and the values in them normally top out at 1.0. We
        wrote values above 1.0 while the display was in its HDR mode, and the
        screen visibly brightened: macOS honours them. That is the mechanism
        the app uses: keep the display in HDR mode with a tiny HDR patch, then
        lift every ordinary pixel into the reserve through those tables.
      </p>

      <h2 id="colour">Why does a naive boost wash out the colours?</h2>
      <p>
        Because the tables hold <em>gamma-encoded</em> values, not light. Our
        first version multiplied them by the brightness factor directly, and
        colours came out flat and pale. Multiplying an encoded value by S
        raises the light by roughly S<sup>2.2</sup>, so channels clip and
        saturation is lost. Making the light S times brighter needs an encoded
        gain of S<sup>1/2.2</sup> instead, applied to the display’s own
        calibration curves rather than replacing them.
      </p>
      <p>
        You can see the maths in the numbers we read back from the display
        (with macOS’s own table-reading call, from a separate process): at a
        4.0× boost the top of the table reads <strong>1.8779</strong>, which
        is 4<sup>1/2.2</sup>, and turning the boost off returns it to{' '}
        <strong>1.0000</strong>. The same rule works downward: our free Extra
        Dim at 60% reads <strong>0.7928</strong>, which is 0.6<sup>1/2.2</sup>.
      </p>

      <h2 id="thermal-state">Does macOS notice the extra heat?</h2>
      <p>
        Not in the reading apps are given. macOS reports a thermal state
        (nominal, fair, serious, critical), and the obvious design is to ease
        off when it rises. So we watched it during a full 4.0× boost:
      </p>
      <ul>
        <li>
          The thermal state stayed at <strong>nominal</strong> throughout.
        </li>
        <li>
          <code>pmset -g therm</code> reported that no thermal warning level
          had been recorded.
        </li>
        <li>
          Seven days of the system’s thermal logs showed{' '}
          <strong>no level changes at all</strong>.
        </li>
      </ul>
      <p>
        The reason: that state tracks pressure on the <em>chip</em>, and the
        heat a bright backlight makes lands in the <em>panel</em>. A
        brightness app that waits for it would, in practice, never ease off.
        macOS does still protect the display itself — Apple documents that it{' '}
        <a href="https://support.apple.com/en-us/101865">limits XDR
        brightness when the display gets too hot</a> — but that is a last
        line of defence, not a reading an app can steer by.
      </p>

      <h2 id="no-thermometer">Can an app measure the panel’s temperature?</h2>
      <p>
        Not from inside the App Store sandbox, as far as we could find — and
        we looked:
      </p>
      <ul>
        <li>
          The display driver exposes only a panel temperature taken{' '}
          <strong>at boot</strong>; the live global temperature field read 0.
        </li>
        <li>
          The live HDR headroom did not drop as the panel warmed: it stayed
          pinned at <strong>4.000</strong> for 28 minutes of full boost.
        </li>
        <li>
          The battery’s temperature sensor, the one real thermometer an app
          can read, moved from <strong>30.23 °C to 30.22 °C</strong> over 20
          minutes at 4.0×. It is blind to heat in the screen.
        </li>
      </ul>
      <p>
        So MaxCandela <em>estimates</em> panel heat instead: a running figure
        that climbs toward how hard the backlight is being driven and falls
        back when it is not, the way a warm object cools. It still watches
        the battery sensor and macOS’s thermal state as well, for a Mac that
        is hot for other reasons, and the lowest limit of the three wins.
      </p>

      <h2 id="settling">Why does the boost settle instead of pulsing?</h2>
      <p>
        Our first heat guard used fixed steps: run at full, cut out at a
        threshold, cool, come back at half, climb, cut out again. On the
        Mac, at the settings we planned to ship, that loop{' '}
        <strong>repeated about every 25 minutes</strong> — because even at
        half power the panel kept gathering heat, so any fixed step reached
        the cut-out again.
      </p>
      <p>
        The version that shipped eases the boost gradually: the warmer the
        estimate, the lower the ceiling, so driving harder always costs
        brightness and the system finds a level the panel can hold. To see it
        in minutes rather than hours we ran it with the heat model sped up.
        It held the full 4.00× boost, then eased the ceiling down —
        1.00, 0.95 … 0.67 — and settled at a table gain of{' '}
        <strong>1.6196</strong> against <strong>1.620</strong> predicted by
        the model. It stayed there, steady, for the three minutes we watched,
        with <strong>no cut-outs</strong>. An automated test in the app’s
        code guards that behaviour.
      </p>

      <h2 id="not-measured">What we have not measured</h2>
      <ul>
        <li>Battery life with the boost on — expect it to be shorter; we have no figure.</li>
        <li>The panel’s actual temperature, for the reasons above.</li>
        <li>
          Any Mac other than this M1 Pro — including the PROLED XDR display,
          and MacBook Pros with an M5 Pro or M5 Max chip, where a reported
          macOS bug may stop table changes reaching the screen (see{' '}
          <Link href="/support/">support</Link>).
        </li>
        <li>Long-term effects of months of daily boosting.</li>
      </ul>
      <p>
        The app’s heat model and its tests are in its{' '}
        <a href={GITHUB_URL}>source code on GitHub</a>, so you can check how
        it decides. For the background — why macOS caps the slider at all and
        how bright each MacBook Pro gets — see{' '}
        <Link href="/how-it-works/">how to make your MacBook screen brighter
        than max</Link>.
      </p>
    </LegalShell>
  );
}
