import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';
import { articleSchema, updatedLabel } from '@/lib/schema';
import { DEVELOPER_NAME } from '@/lib/site';

/*
 * Sources, read 2026-12-14:
 *  - caffeinate: `man caffeinate` (macOS 26): no flags = prevent idle sleep;
 *    -d display, -i system idle, -m disk, -s system (AC power only), -u user
 *    active, -t seconds, -w pid; with a utility, held while it runs.
 *  - pmset -g assertions: `man pmset` ("displays a summary of power
 *    assertions"); output sections "Assertion status system-wide" and
 *    "Listed by owning process".
 *  - Lock Screen labels: mac-help mh11784 (same in the macOS 27 guide).
 *  - "Prevent automatic sleeping on power adapter when the display is off"
 *    (laptops; desktops: Energy ▸ "Prevent automatic sleeping when the display
 *    is off"): mac-help mchle41a6ccd.
 *  - Closing the lid sleeps a Mac laptop: mac-help mh10330. Closed-display
 *    use needs power plus an external display, keyboard and mouse: support
 *    102501.
 *  - Keep Awake: the app's own code (Tools/KeepAwakeTool.swift) — an
 *    IOPMAssertion of type PreventUserIdleDisplaySleep named "MaxCandela Keep
 *    Awake", durations 30 min / 1 / 2 / 4 h / until off, free.
 */

const PATH = '/keep-mac-awake/';
const TITLE = 'How to keep a Mac awake and the screen on';
const SEO_TITLE = 'How to keep a Mac awake: caffeinate, settings or menu bar';
const DESCRIPTION =
  'Three ways to stop a Mac sleeping: the caffeinate command, the Lock Screen and Battery settings, or a menu-bar switch. Plus why closing the lid still sleeps it.';
const SOURCE = 'app/keep-mac-awake/page.tsx';

export const metadata: Metadata = pageMetadata({
  path: PATH,
  title: SEO_TITLE,
  description: DESCRIPTION,
});

const APPLE = {
  lockScreen: 'https://support.apple.com/guide/mac-help/mh11784/mac',
  sleepOptions: 'https://support.apple.com/guide/mac-help/mchle41a6ccd/mac',
  sleep: 'https://support.apple.com/guide/mac-help/mh10330/mac',
  closedDisplay: 'https://support.apple.com/en-us/102501',
};

export default function KeepAwakePage() {
  return (
    <LegalShell path={PATH} title={TITLE} crumb="Keep a Mac awake" updated={updatedLabel(SOURCE)}>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{
          __html: JSON.stringify(
            articleSchema({
              path: PATH,
              headline: TITLE,
              description: DESCRIPTION,
              source: SOURCE,
              section: 'macOS',
              keywords: [
                'keep Mac awake',
                'caffeinate',
                'prevent Mac sleep',
                'keep screen on Mac',
              ],
            }),
          ),
        }}
      />
      <p className="legal-byline">
        By {DEVELOPER_NAME}, the developer of MaxCandela. Commands checked against macOS’s own
        manual pages; setting names are Apple’s.
      </p>

      <h2 id="short-answer">The short answer</h2>
      <ul>
        <li>
          <strong>For now, from Terminal:</strong> run{' '}
          <code>caffeinate -d</code> to keep the screen on, and press
          Control-C when you are done.
        </li>
        <li>
          <strong>For good:</strong> change when the display turns off in
          System Settings ▸ Lock Screen.
        </li>
        <li>
          <strong>From the menu bar:</strong> a switch such as Keep Awake in
          our free app, <Link href="/">MaxCandela</Link>, with a timer.
        </li>
      </ul>
      <p>
        Closing a MacBook’s lid is a different matter —{' '}
        <a href="#lid">see below</a>.
      </p>

      <h2 id="caffeinate">How do you keep a Mac awake with caffeinate?</h2>
      <p>
        <code>caffeinate</code> is built into macOS. It keeps the Mac awake
        for as long as it runs, then lets it sleep normally again — nothing is
        changed in your settings. Open Terminal and run one of these:
      </p>
      <div className="table-scroll">
        <table>
          <thead>
            <tr>
              <th scope="col">Command</th>
              <th scope="col">What it does</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row"><code>caffeinate</code></th>
              <td>Stops the Mac idle-sleeping until you press Control-C. The screen can still turn off.</td>
            </tr>
            <tr>
              <th scope="row"><code>caffeinate -d</code></th>
              <td>Also keeps the display from sleeping.</td>
            </tr>
            <tr>
              <th scope="row"><code>caffeinate -d -t 3600</code></th>
              <td>The same, for 3,600 seconds (one hour), then stops by itself.</td>
            </tr>
            <tr>
              <th scope="row"><code>caffeinate -i make</code></th>
              <td>Stays awake while a command runs (here, <code>make</code>) and stops when it finishes.</td>
            </tr>
            <tr>
              <th scope="row"><code>caffeinate -w 1234</code></th>
              <td>Stays awake until the process with ID 1234 exits.</td>
            </tr>
            <tr>
              <th scope="row"><code>caffeinate -s</code></th>
              <td>Prevents the system from sleeping — valid only while the Mac is on power.</td>
            </tr>
          </tbody>
        </table>
      </div>
      <p>
        <code>man caffeinate</code> in Terminal lists every option.
      </p>

      <h2 id="settings">How do you stop the screen turning off in System Settings?</h2>
      <p>
        Two settings decide when a Mac goes dark on its own:
      </p>
      <ul>
        <li>
          System Settings ▸ Lock Screen ▸ <em>Turn display off on battery when
          inactive</em> and <em>Turn display off on power adapter when
          inactive</em> — pick a longer time (
          <a href={APPLE.lockScreen}>Apple’s guide</a>).
        </li>
        <li>
          On a Mac laptop, System Settings ▸ Battery ▸ Options ▸{' '}
          <em>Prevent automatic sleeping on power adapter when the display is
          off</em> keeps the Mac running while plugged in even after the
          screen goes dark. On a desktop Mac the same switch is under Energy (
          <a href={APPLE.sleepOptions}>Apple’s guide</a>).
        </li>
      </ul>
      <p>
        These stay as you set them, so remember to change them back if you
        only needed the Mac awake for one long download or presentation.
      </p>

      <h2 id="menu-bar">Is there a menu-bar switch?</h2>
      <p>
        Yes — <Link href="/">MaxCandela</Link>, our menu-bar toolbox,
        includes <strong>Keep Awake</strong> as one of its free tools. Choose
        how long from the ☀️ menu — 30 minutes, 1, 2 or 4 hours, or until you
        turn it off — and the time left shows in the menu. It does what{' '}
        <code>caffeinate -d</code> does: keeps the display from sleeping, and
        lets go when the time is up, when you choose Off, or when you quit the
        app. No settings are changed.
      </p>

      <h2 id="lid">Why does the Mac still sleep when I close the lid?</h2>
      <p>
        Closing the display is how a Mac laptop goes to sleep (
        <a href={APPLE.sleep}>Apple’s guide</a>). Keep Awake and caffeinate’s{' '}
        <code>-d</code> and <code>-i</code> options only stop{' '}
        <em>idle</em> sleep — the kind that happens when you stop using the
        Mac. To use a MacBook with the lid closed, Apple’s requirements are
        an external display, power, and an external keyboard and mouse (
        <a href={APPLE.closedDisplay}>Apple</a>).
      </p>

      <h2 id="what-is-keeping-it-awake">What is keeping my Mac awake?</h2>
      <p>
        The opposite problem: a Mac that will not sleep. In Terminal,{' '}
        <code>pmset -g assertions</code> shows every request to keep the Mac
        or its display awake, under “Listed by owning process” — so you can
        see which app is holding it. MaxCandela’s appears there as “MaxCandela
        Keep Awake” while it is on.
      </p>
    </LegalShell>
  );
}
