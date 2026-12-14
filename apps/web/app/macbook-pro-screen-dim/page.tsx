import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { articleSchema, updatedLabel } from '@/lib/schema';
import { DEVELOPER_NAME } from '@/lib/site';

/*
 * Every setting name and behaviour below is quoted from Apple's own pages,
 * read on 2026-12-14 (macOS 26 guide; the Lock Screen and Accessibility pages
 * read the same in the macOS 27 guide). Links are version-less, so they open
 * the reader's current guide.
 *  - Automatic brightness: mac-help mchlp2704 ("appear only if your Mac has an
 *    ambient light sensor").
 *  - Slightly dim the display on battery / Optimize video streaming while on
 *    battery (plays HDR as SDR): mac-help mchlfc3b7879. Laptops only.
 *  - True Tone adjusts "the color and intensity": support 102147.
 *  - Reference modes may make the slider unavailable: support 108321.
 *  - Heat limit, warning icon, Apple's fixes, 77 °F service note: support 101865.
 *  - Low Power Mode: Apple says only that it "reduces energy use"; it does NOT
 *    document lower brightness, so this page does not claim it.
 * The SDR cap figures (500–600 vs 1,000 nits) are sourced on /how-it-works/.
 */

const PATH = '/macbook-pro-screen-dim/';
const TITLE = 'Why is my MacBook Pro screen so dim?';
const SEO_TITLE = 'Why is my MacBook Pro screen so dim? 7 causes and fixes';
const DESCRIPTION =
  'Automatic brightness, dimming on battery, True Tone, a reference mode, heat: what holds a MacBook Pro screen down, and the fix for each one.';
const SOURCE = 'app/macbook-pro-screen-dim/page.tsx';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: SEO_TITLE,
  description: DESCRIPTION,
});

const APPLE = {
  autoBrightness: 'https://support.apple.com/guide/mac-help/mchlp2704/mac',
  battery: 'https://support.apple.com/guide/mac-help/mchlfc3b7879/mac',
  trueTone: 'https://support.apple.com/en-us/102147',
  referenceModes: 'https://support.apple.com/en-us/108321',
  hotLimit: 'https://support.apple.com/en-us/101865',
  lockScreen: 'https://support.apple.com/guide/mac-help/mh11784/mac',
  lowPower: 'https://support.apple.com/guide/mac-help/mh35848/mac',
};

export default function ScreenDimPage() {
  return (
    <LegalShell path={PATH} title={TITLE} crumb="Dim screen" updated={updatedLabel(SOURCE)}>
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
                'MacBook Pro screen dim',
                'Mac brightness too low',
                'automatic brightness',
                'True Tone',
                'XDR brightness limited',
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
        Work down this list — the first five are settings you can change in a
        minute:
      </p>
      <ol>
        <li><a href="#auto">Automatic brightness</a> is lowering it for the room.</li>
        <li><a href="#battery">The Mac dims the display on battery.</a></li>
        <li><a href="#true-tone">True Tone</a> is adjusting it to the light around you.</li>
        <li><a href="#reference-mode">A reference mode</a> has fixed the brightness.</li>
        <li><a href="#sleep">The screen is about to sleep.</a></li>
        <li><a href="#heat">macOS is limiting brightness because of heat.</a></li>
        <li>
          <a href="#the-cap">It really is the maximum for everyday content</a>{' '}
          — about 500–600 nits indoors, on a panel that can do 1,000.
        </li>
      </ol>

      <h2 id="auto">1. Is automatic brightness turning it down?</h2>
      <p>
        On a Mac with an ambient light sensor, macOS adjusts the brightness to
        the room. In a dim room that means a dimmer screen than the slider
        position suggests. Turn it off in System Settings ▸ Displays ▸{' '}
        <em>Automatically adjust brightness</em> (
        <a href={APPLE.autoBrightness}>Apple’s guide</a>), then set the slider
        yourself. On 2024 and later MacBook Pros it is worth turning back on
        outdoors: it is what lets everyday content go brighter in bright light.
      </p>

      <h2 id="battery">2. Does it get dimmer when you unplug?</h2>
      <p>
        That is a Mac laptop setting: System Settings ▸ Battery ▸ Options ▸{' '}
        <em>Slightly dim the display on battery</em>. Apple describes it as
        conserving energy “by dimming the display when your Mac is not
        plugged in”. Turn it off to keep the same brightness on battery (
        <a href={APPLE.battery}>Apple’s guide</a>).
      </p>
      <p>
        The same page has <em>Optimize video streaming while on battery</em>,
        which plays HDR video in standard dynamic range on battery — so HDR
        highlights look less bright when you are unplugged. Turn it off if
        that matters more to you than battery life.
      </p>
      <p>
        Low Power Mode is often blamed too. Apple’s description is that it
        “reduces energy use to increase battery life”, and it does not list
        lower brightness among its effects (
        <a href={APPLE.lowPower}>Apple’s guide</a>).
      </p>

      <h2 id="true-tone">3. Is True Tone adjusting it?</h2>
      <p>
        True Tone adjusts “the color and intensity” of the display to match
        the ambient light (<a href={APPLE.trueTone}>Apple</a>), so the screen
        can look warmer and softer in some rooms. Switch it off in System
        Settings ▸ Displays to compare. Night Shift is different: Apple
        describes it only as making the display’s colours warmer.
      </p>

      <h2 id="reference-mode">4. Has a reference mode fixed the brightness?</h2>
      <p>
        MacBook Pros with a Liquid Retina XDR or PROLED XDR display have{' '}
        <em>presets</em> (reference modes) in System Settings ▸ Displays, also
        reachable from Control Center ▸ Display. Each one “sets the color
        space, white point, gamma, and brightness”, and Apple warns that the
        brightness slider and keys “might not be available” in some of them (
        <a href={APPLE.referenceModes}>Apple</a>). If the slider is greyed out
        or stuck, choose the default <em>Apple XDR Display</em> preset again.
      </p>

      <h2 id="sleep">5. Does it dim after a minute or two of not touching it?</h2>
      <p>
        That is the step before the display turns off. When it happens is set
        in System Settings ▸ Lock Screen ▸ <em>Turn display off on battery when
        inactive</em> and <em>Turn display off on power adapter when
        inactive</em> (<a href={APPLE.lockScreen}>Apple’s guide</a>). To keep
        the screen on for a while without changing those, see{' '}
        <Link href="/keep-mac-awake/">how to keep a Mac awake</Link>.
      </p>

      <h2 id="heat">6. Is macOS limiting the brightness because of heat?</h2>
      <p>
        On a MacBook Pro with Liquid Retina XDR (and the Pro Display XDR),
        macOS limits the brightness if the room is hot and very bright
        content has been on screen for a long time. You will see a warning
        icon by itself or next to the display icon in the menu bar, or in
        Control Center’s Display menu. Apple’s fixes (
        <a href={APPLE.hotLimit}>its article</a>):
      </p>
      <ul>
        <li>quit apps that work the Mac hard, and close windows showing HDR content;</li>
        <li>switch to the <em>Apple XDR Display</em> preset;</li>
        <li>lower the room temperature;</li>
        <li>put the Mac to sleep and let the display cool for 5–10 minutes.</li>
      </ul>
      <p>
        Apple suggests contacting it for service if this happens when the
        room is cooler than 77 °F (25 °C).
      </p>

      <h2 id="the-cap">7. Is it just the maximum?</h2>
      <p>
        Often, yes. On a 14″ or 16″ MacBook Pro from 2021 or later, macOS
        stops everyday content at about 500–600 nits indoors, while the panel
        is rated for 1,000 nits sustained. The rest is kept for HDR video.{' '}
        <Link href="/how-it-works/">How to make your MacBook screen brighter
        than max</Link> has the figures for each model, the free settings that
        help, and why a white wallpaper does not.
      </p>
      <p>
        Unlocking that reserve for everything on screen is what our app,{' '}
        <Link href="/">MaxCandela</Link>, does — free to try for 14 days. On a
        MacBook Air or an ordinary external monitor there is no reserve: the
        top of the slider really is the top.
      </p>
    </LegalShell>
  );
}
