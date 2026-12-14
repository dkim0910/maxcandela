import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { articleSchema, updatedLabel } from '@/lib/schema';
import { DEVELOPER_NAME } from '@/lib/site';

/*
 * Sources, read 2026-12-14:
 *  - Reduce White Point is NOT a Mac setting: apple.com/accessibility/features
 *    lists it for iPhone, iPad, Apple TV 4K and Apple Vision Pro only, and the
 *    Mac's Accessibility ▸ Display page (mac-help unac089, macOS 26 and 27)
 *    has no such option. Do not tell Mac users to look for it.
 *  - Dark Mode: System Settings ▸ Appearance (mac-help mchl52e1c2d2).
 *  - Night Shift: "make your display colors warmer" (mac-help mchl97bc676d).
 *  - Extra Dim: the app's own code — floor GammaController.minimumDim = 0.2
 *    (a fifth of the normal light), applied to every display the boost is not
 *    driving (BrightnessController.applyIdleState), free (no licence check).
 *    Measured: 60% reads back as 0.7928 = 0.6^(1/2.2).
 */

const PATH = '/make-mac-screen-darker/';
const TITLE = 'How to make a Mac screen darker than the lowest brightness';
const SEO_TITLE = 'Make a Mac screen darker than the lowest brightness';
const DESCRIPTION =
  'macOS has no setting below the bottom of the brightness slider — Reduce White Point is iPhone and iPad only. What does work on a Mac, built-in and free.';
const SOURCE = 'app/make-mac-screen-darker/page.tsx';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: SEO_TITLE,
  description: DESCRIPTION,
});

const APPLE = {
  features: 'https://www.apple.com/accessibility/features/',
  accessibilityDisplay: 'https://support.apple.com/guide/mac-help/unac089/mac',
  darkMode: 'https://support.apple.com/guide/mac-help/mchl52e1c2d2/mac',
  nightShift: 'https://support.apple.com/guide/mac-help/mchl97bc676d/mac',
};

export default function DarkerPage() {
  return (
    <LegalShell path={PATH} title={TITLE} crumb="Darker screen" updated={updatedLabel(SOURCE)}>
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
                'Mac screen darker than lowest',
                'dim Mac screen below minimum',
                'reduce white point Mac',
                'Extra Dim',
              ],
            }),
          ),
        }}
      />
      <p className="legal-byline">
        By {DEVELOPER_NAME}, the developer of MaxCandela. Setting names are Apple’s, linked to
        Apple’s own pages.
      </p>

      <h2 id="short-answer">The short answer</h2>
      <p>
        macOS has no built-in setting that takes a Mac’s screen below the
        bottom of the brightness slider. The setting people remember from
        their phone, <em>Reduce White Point</em>, is not on the Mac: Apple
        lists it for iPhone, iPad, Apple TV and Apple Vision Pro only (
        <a href={APPLE.features}>Apple’s accessibility features</a>), and the
        Mac’s own Accessibility ▸ Display settings have no equivalent (
        <a href={APPLE.accessibilityDisplay}>Apple’s guide</a>).
      </p>
      <p>What helps in a dark room:</p>
      <ol>
        <li><a href="#dark-mode">Dark Mode</a> — less white on screen, free and built in.</li>
        <li><a href="#night-shift">Night Shift</a> — warmer colours, easier on the eyes at night.</li>
        <li><a href="#monitor">An external monitor’s own menu</a>, separate from macOS.</li>
        <li>
          <a href="#extra-dim">A dimming app</a> — our free Extra Dim takes any
          display down to a fifth of its normal light.
        </li>
      </ol>

      <h2 id="dark-mode">Does Dark Mode make the screen darker?</h2>
      <p>
        It does not change the backlight, but it turns most of what is on
        screen from white to dark grey, which is most of what makes a screen
        glare at night. Choose it in System Settings ▸ Appearance ▸ Dark (
        <a href={APPLE.darkMode}>Apple’s guide</a>). Many websites and apps
        follow it automatically.
      </p>

      <h2 id="night-shift">What about Night Shift?</h2>
      <p>
        Night Shift makes the display’s colours warmer (
        <a href={APPLE.nightShift}>Apple’s guide</a>). It is not a brightness
        control, but warm, dim light is easier to look at late at night than
        cool white. Set it in System Settings ▸ Displays ▸ Night Shift, on a
        schedule if you like.
      </p>

      <h2 id="monitor">Can an external monitor go darker?</h2>
      <p>
        Often, through its own buttons and on-screen menu: the monitor’s own
        brightness setting is separate from anything macOS controls. Lower it
        there first, then dim further from the Mac.
      </p>

      <h2 id="extra-dim">How do you dim below the minimum on a Mac?</h2>
      <p>
        With an app that scales the light the display puts out. Our app,{' '}
        <Link href="/">MaxCandela</Link>, has one called <strong>Extra Dim</strong>:
      </p>
      <ul>
        <li>
          <strong>Free</strong>, with no trial and no time limit — it is one of
          the app’s free tools.
        </li>
        <li>
          A slider in the ☀️ menu bar menu: all the way left is off, all the
          way right is <strong>a fifth of the normal light</strong>. It stops
          there on purpose — a screen dimmed to black cannot be used to undim
          itself.
        </li>
        <li>
          It works on <strong>any display</strong> the Mac drives, built-in or
          external, on any Mac with macOS 15.6 or later — it does not need an
          XDR display.
        </li>
        <li>
          It works on top of the brightness slider, so the slider still does
          what it always did.
        </li>
        <li>
          Turning it off, or quitting the app, puts the display straight back
          to normal: nothing is changed in macOS’s settings.
        </li>
      </ul>
      <p>
        It works through the display’s colour tables, the same way the app’s
        brightness boost does, only downward — we{' '}
        <Link href="/xdr-brightness-measurements/">measured the maths</Link>{' '}
        on a MacBook Pro. One caveat: on MacBook Pros with an M5 Pro or M5 Max
        chip, a reported macOS bug may stop changes like this from reaching
        the screen, so check it there before relying on it (see{' '}
        <Link href="/support/">support</Link>).
      </p>
      <p>
        Want the opposite? On a 14″ or 16″ MacBook Pro the screen can also go{' '}
        <Link href="/how-it-works/">brighter than the slider allows</Link>.
      </p>
    </LegalShell>
  );
}
