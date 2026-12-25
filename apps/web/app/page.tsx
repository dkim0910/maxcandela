'use client';

import Link from 'next/link';
import NavBar from '@/components/NavBar';
import SiteFooter from '@/components/SiteFooter';
import ScrollLink from '@/components/ScrollLink';
import BeforeAfter from '@/components/BeforeAfter';
import FilmPlayer from '@/components/FilmPlayer';
import { MenuShot, MockMenuBar } from '@/components/MenuMock';
import { useBoost } from '@/components/BoostProvider';
import { APP_STORE_URL, DEVELOPER_ID, SITE_NAME, SITE_ORIGIN, SITE_URL } from '@/lib/site';

// The film under the hero (2026-12-22, Daniel: deploy the website videos;
// remade 2026-12-26 with 30 tools and Currency, and no numbers in the voice):
// the 44-second website video with narration (Gemini TTS, voice Arlo) and
// burned-in captions, copied from the maintainer's marketing folder
// ("MaxCandela website video", outside the repo, with its source, render
// script and YouTube notes) into public/media. Its chapters are its YouTube
// chapters; their text is this page's own wording (the hero, the tools and
// the widgets note), so the section says nothing the page doesn't.
const FILM = {
  src: '/media/maxcandela-how-it-works.mp4',
  poster: '/media/maxcandela-how-it-works-poster.jpg',
  length: '0:44',
  seconds: 44,
  chapters: [
    {
      at: '0:00',
      title: 'Every tool, one menu-bar icon',
      text: 'Click the icon in your menu bar and every tool is right there.',
    },
    {
      at: '0:15',
      title: 'Free tools, and widgets',
      text: 'Keep Awake, Focus, clipboard tools, AI usage and a scratchpad are free, with no time limit. The widgets are free too.',
    },
    {
      at: '0:27',
      title: 'Pro, and a brighter screen',
      text: 'Pro adds screenshots with markup, an extra Dock, per-app volume and an XDR brightness boost for MacBook Pro.',
    },
  ],
} as const;

// Responsive sources for the comparison slider. The originals are 3456×2234
// PNGs made by scripts/make-compare-shots.sh (the real menu on a drawn
// desktop), far more than the 1240px box can show, so they are re-encoded to
// WebP at 1× and 2× the container width by scripts/optimize-web-images.sh.
const COMPARE_WIDTH = 2480;
const COMPARE_HEIGHT = 1604;
const COMPARE_NORMAL = {
  src: '/compare-normal-2480.webp',
  srcSet: '/compare-normal-1240.webp 1240w, /compare-normal-2480.webp 2480w',
};
const COMPARE_BOOSTED = {
  src: '/compare-boosted-2480.webp',
  srcSet: '/compare-boosted-1240.webp 1240w, /compare-boosted-2480.webp 2480w',
};

// The free tools. Each line states what the app does today — check it
// against apps/macos/Sources/MaxCandela/Tools before adding or rewording a
// card. Kept to one line each: the page lists 30 tools, and full-sentence
// descriptions turned the list into a wall of grey text (2026-11-26). The
// counts in the copy are derived from these arrays: "16 free" is
// TOOLS.length (15) + Extra Dim (free since 2026-11-22), "30" is TOOLS +
// PRO_TOOLS (12) + the three display tools. Hide Menu Bar Icons is counted
// although macOS 27 hides it (see its line); Window Snapping is not — the
// App Store build hides it everywhere (WindowSnapTool.isAvailable).
const TOOLS = [
  { title: 'Keep Awake', text: 'Keeps the display on for half an hour, a few hours, or until you say so.' },
  { title: 'Timer', text: 'A countdown beside the menu-bar icon that chimes when it’s done.' },
  { title: 'Focus', text: 'Work in 25, 50 or 90-minute blocks with breaks in between.' },
  { title: 'Breaks', text: 'Reminds you to look 20 feet away for 20 seconds, then gets out of the way.' },
  { title: 'Clipboard tools', text: 'Change case, trim, sort lines, encode, format JSON. Optional short history.' },
  { title: 'Scratchpad', text: 'A small floating notes window that saves as you type.' },
  { title: 'Color picker', text: 'Any colour on screen, as a hex code on your clipboard.' },
  { title: 'Generate', text: 'A UUID, password, timestamp, filler text or QR code in one click.' },
  { title: 'Currency', text: 'An amount in the currencies you choose, at the European Central Bank’s daily rates.' },
  { title: 'World clock', text: 'The time in your cities, and whether it’s already tomorrow there.' },
  { title: 'Calendar', text: 'This month as a grid in the menu, with week numbers.' },
  { title: 'Sound', text: 'Switch speakers, headphones and mics, and mute the mic.' },
  { title: 'System at a glance', text: 'CPU, memory, swap, disk, battery health and uptime, plus your local IP if you switch it on.' },
  { title: 'AI Usage', text: 'What you’ve used or spent at OpenAI, Claude, Gemini and more, plus your Claude plan’s 5-hour and weekly limits.' },
  { title: 'Desktop', text: 'Hide your desktop icons, or paint the menu bar black so the notch blends in.' },
];

// The System tool (Tools/SystemTool.swift): what its pins and its widget show.
// Never the fans or the CPU temperature: no App Store build has them.
const SYSTEM = [
  { title: 'Pin any figure', text: 'CPU, memory, swap, free disk space, battery, battery health, uptime or local IP, live in the menu bar.' },
  { title: 'On a widget too', text: 'The large System widget shows CPU, memory, disk, battery, battery health and uptime, on your desktop or in Notification Center.' },
  { title: 'Local IP, if you want it', text: 'Hidden until you turn on Show Local IP. One switch for the menu, the menu bar and the widget.' },
];
const SYSTEM_MENU_WIDTH = 289;
const SYSTEM_MENU_HEIGHT = 237;

// The desktop widgets (apps/macos/WidgetExtension, in the app since 2.1.14):
// one line each, checked against the widget's own file. They are not counted
// as tools: each shows or switches a tool that is already in the lists. The
// picture beside them is drawn from the extension's view code with its sample
// figures (scripts/make-app-screenshots.sh, then optimize-web-images.sh).
const WIDGETS = [
  { title: 'Switches', text: 'Turn the boost, Keep Awake, Extra Dim, Hide Desktop Icons, Dim Background Windows and the Extra Dock on and off. Also as icons only.' },
  { title: 'Timer & Focus', text: 'Start a timer or a focus session, pause, skip or stop it, and watch it count down.' },
  { title: 'AI Usage', text: 'Your Claude plan’s 5-hour and weekly limits, and what your other linked accounts have used or have left.' },
  { title: 'System', text: 'CPU, memory, free disk space and battery. The large size adds battery health and uptime, plus your local IP if you switch it on.' },
  { title: 'World Clock', text: 'The time in the cities you chose.' },
  { title: 'Currency', text: 'The exchange rates you chose, at the European Central Bank’s daily rates.' },
];
const WIDGETS_WIDTH = 704;
const WIDGETS_HEIGHT = 524;

// The Pro tools — each one stands in for an app people buy on its own. The
// macOS permission each asks for on first use is listed once, under the
// list (and in the FAQ), not on every line; check those against the tool's
// type comment in apps/macos before changing either.
const PRO_TOOLS = [
  { title: 'Screenshot and markup', text: 'Capture, then add arrows and text, pixelate, redact, crop. Copy or save.' },
  { title: 'Copy text from screen', text: 'Drag over a video, image or PDF; its text lands on your clipboard. Read on your Mac.' },
  { title: 'Scan QR code from screen', text: 'Read a QR code or barcode off a slide, a web page or a call.' },
  { title: 'Clipboard manager', text: 'Your last 200 copies, searchable, on ⌃⌥⌘V. Pin what you reuse.' },
  { title: 'File Shelf', text: 'Park files mid-task, drag them out later. Convert images, merge PDFs.' },
  { title: 'App Volume', text: 'A volume slider for each app that’s playing sound, up to 200%.' },
  { title: 'Bluetooth', text: 'Connect or disconnect paired headphones, keyboards and mice in one click.' },
  { title: 'Dim background windows', text: 'Darken every window except the app you’re working in.' },
  { title: 'Extra Dock', text: 'A second Dock for apps, folders, files and websites, anywhere on screen.' },
  { title: 'Hide menu bar icons', text: 'Tuck icons you rarely need behind a chevron. macOS 26 and earlier.' },
  { title: 'Shortcuts', text: 'Run any shortcut from Apple’s Shortcuts app from the menu.' },
  { title: 'Next meeting', text: 'What’s next on your calendar, with a Join button for video calls.' },
];

// The display tools. The boost and Warmth are MaxCandela Pro; Extra Dim is
// free (BrightnessController.idleScale takes no licence).
const FEATURES = [
  {
    title: 'XDR brightness boost',
    tier: 'Pro',
    text: 'Lifts the whole screen, every app and window, past the cap macOS puts on everyday content. MacBook Pro XDR displays.',
  },
  {
    title: 'Extra Dim',
    tier: 'Free',
    text: 'Takes the screen below the lowest step of the brightness keys, for a dark room. Any Mac.',
  },
  {
    title: 'Warmth',
    tier: 'Pro',
    text: 'A warmer white, all day or only at night, easing in over half an hour. Any Mac.',
  },
  {
    title: 'True colors',
    tier: null,
    text: 'The boost keeps your display’s ColorSync profile. Brighter, not washed out.',
  },
  {
    title: 'Looks after your Mac',
    tier: null,
    text: 'Stays inside the limits macOS sets for HDR, eases off as the panel warms, and cuts out if it gets too hot.',
  },
  {
    title: 'Works the way you do',
    tier: null,
    text: 'A keyboard shortcut, pause on battery, boost only in apps you choose, leave a second monitor alone.',
  },
];

const FAQS = [
  {
    q: 'Is this safe for my display?',
    a: 'Yes. MaxCandela uses the same HDR headroom macOS itself uses for HDR video, and never asks for more than the limit macOS reports at that moment — a limit macOS lowers by itself on battery and in heat. It also runs its own heat protection on top, because in our tests macOS’s own thermal reading stayed at “nominal” through a full boost: the heat lands in the panel, and that reading watches the chip.',
  },
  {
    q: 'Does the screen get warm — and what does MaxCandela do about it?',
    a: 'It does: brightness is power, and power is heat, so a boosted display runs warmer than usual. MaxCandela keeps track of how hard and how long it has been driving your panel and steadily lowers the boost as that adds up, settling at a level your Mac can hold rather than running flat out indefinitely. If things go further — a genuinely hot machine — it cuts the boost completely and hands the display back to macOS, then brings it back once you’ve cooled down. The menu tells you which of those is happening, and you can switch the boost off yourself at any time.',
  },
  {
    q: 'When I turn the boost off, does my screen stay dimmed?',
    a: 'No. Turning MaxCandela off puts your display back exactly where it was — at your normal brightness, with nothing dimmed. MaxCandela never lowers your baseline; it only adds brightness on top while it’s on, then hands everything back untouched. If the screen looks a little dim for a second right after, that’s just your eyes adjusting from the brighter level — the display itself is unchanged. (The one exception is if macOS itself reports critical thermal pressure, when MaxCandela dims slightly below normal to help — and that restores itself too.)',
  },
  {
    q: 'Which Macs are supported?',
    a: 'Every tool except the brightness boost runs on any Mac with macOS 15.6 or later — MacBook Air, iMac and Mac mini included — with one exception: Hide Menu Bar Icons is offered on macOS 26 and earlier only, because macOS 27 has its own menu-bar overflow and the App Store sandbox blocks the technique there. The brightness boost needs a display with HDR headroom: a MacBook Pro 14″ or 16″ with the Liquid Retina XDR display, or a Pro Display XDR. Those panels can sustain ~1,000 nits while macOS holds everyday content at 500–600 indoors. MacBook Air, iMac and ordinary external monitors have no headroom to unlock. Two newer cases we have not been able to confirm: MacBook Pros with an M5 Pro or M5 Max chip, where a macOS bug is reported to stop display adjustments of this kind from taking effect, and the PROLED XDR display, which we have not tested. The app tells you straight away if your display has no headroom, the browser demo on this page is an honest test, and the boost is free to try for 14 days — check that the boost visibly works on your Mac before you buy.',
  },
  {
    q: 'What is free and what is Pro?',
    a: 'The 15 everyday tools — Keep Awake, Timer, Focus, Breaks, the clipboard text tools with a short history, Scratchpad, the color picker, Generate, Currency, World Clock, the Calendar month view, Sound, the system read-out, AI Usage and Desktop — are free with no time limit. So are Extra Dim and the desktop widgets, where a switch for a Pro tool needs Pro. MaxCandela Pro adds the twelve Pro tools (Screenshot, Copy Text from Screen, Scan QR Code from Screen, the clipboard manager, File Shelf, App Volume, Bluetooth, Dim Background Windows, Extra Dock, Hide Menu Bar Icons, Shortcuts and Next Meeting), events in the Calendar month view, the XDR brightness boost and Warmth. Pro is free for 14 days, then $1.99/month or $14.99 once.',
  },
  {
    q: 'Which tools ask for a system permission?',
    a: 'Six of the Pro tools, and only when you first use them. Screenshot, Copy Text from Screen and Scan QR Code from Screen need Screen Recording, to capture what you select and nothing else. Next Meeting needs Calendar access (the Calendar month view shows events only if you have already granted it, and never asks). Bluetooth needs Bluetooth access, to list and connect your paired devices. App Volume needs System Audio Recording: to change one app’s volume, macOS passes that app’s sound through MaxCandela, which plays it at the level you set — live, never recorded or sent. None of the free tools asks for anything, and MaxCandela never asks at launch.',
  },
  {
    q: 'Will it drain my battery?',
    a: 'Brightness costs power — the boost uses more battery, just like HDR video playback does. Toggle it off when you don’t need it, or switch on “Pause Boost on Battery” under Options and it will wait until you’re plugged in.',
  },
  {
    q: 'How does the free trial work?',
    a: 'Download free from the Mac App Store and get 14 days with all of Pro unlocked as well as the free tools. The clock starts when your Apple ID first downloads MaxCandela, so open it soon after installing to get the full 14 days. After that, keep Pro for $1.99/month or unlock it forever for $14.99; the everyday tools stay free either way. One purchase works on all Macs signed into your Apple ID.',
  },
  {
    q: 'I have a promo code — how do I use it?',
    a: 'Redeem it at apps.apple.com/redeem, or in the App Store app on your Mac → your name → “Redeem Gift Card or Code”, using the same Apple Account. That route works for every kind of code. The ☀️ menu also has “Purchases ▸ Redeem Code…”, but Apple’s in-app sheet only takes subscription offer codes — a one-off Lifetime code has to go through the App Store. A code unlocks MaxCandela straight away: it does not wait for your free trial to run out, and it replaces the trial rather than being added on to the end of it. If the menu still shows a trial afterwards, choose “Purchases ▸ Restore Purchases”.',
  },
  {
    q: 'Why doesn’t macOS just allow this?',
    a: 'macOS reserves the panel’s extra brightness for HDR content to protect battery and thermals by default. MaxCandela lets you choose when everyday content deserves the same headroom.',
  },
];

export default function Home() {
  // Site-wide boost state — the video overlay itself renders from the root
  // layout (BoostProvider), so it stays active on every page.
  const { enabled, supported, isMac, unlocker, toggle } = useBoost();

  // The demo is a macOS-only claim, so a phone gets its own state rather than
  // a working toggle: `(dynamic-range: high)` matches on iPhone 12+ and many
  // HDR Android phones, and brightening someone's phone would imply an app
  // that cannot help them. `note` is the long explanation — it sits under the
  // pill instead of inside it, so the pill stays a pill.
  const status =
    supported === null || isMac === null
      ? { cls: 'status-off', text: 'Checking your display…', note: null }
      : !isMac
        ? {
            cls: 'status-unsupported',
            text: 'Open this page on a MacBook Pro to try the demo',
            note: 'MaxCandela is a macOS app. The browser demo needs the same XDR display the app does, so it only runs on a Mac.',
          }
        : !supported
          ? {
              cls: 'status-unsupported',
              text: 'No HDR headroom on this display',
              note: 'MaxCandela needs a MacBook Pro 14″/16″ (2021 or later) or a Pro Display XDR. MacBook Air and standard monitors have no headroom to unlock.',
            }
          : enabled
            ? {
                cls: 'status-on',
                text: 'Boost active — this page is now brighter than macOS normally allows',
                note: null,
              }
            : { cls: 'status-off', text: 'Boost off — normal brightness', note: null };

  return (
    // Wrapper (normal flow) so Next's scroll restoration targets this, not the
    // fixed <NavBar> — avoids the "Skipping auto-scroll" console warning.
    <div>
      {/* Describes THIS page: the app itself and the FAQ actually rendered
          below. Site-wide Organization/WebSite identity lives in the layout.
          Inline JSON-LD renders straight into the prerendered HTML, so being
          inside a client component costs nothing. */}
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(homeSchema) }}
      />
      <NavBar />

      <main className="main">
        {/* ---- Hero: the whole section is a MacBook screen. The system menu
            bar runs across the top, the headline sits on the desktop, and
            the app's menu drops open from its ☀ icon at the right. ---- */}
        <section className="hero">
          <div className="mock-notch" aria-hidden="true" />
          <MockMenuBar />
          <div className="hero-desktop">
          <div className="hero-copy">
            <p className="kicker">Menu-bar toolbox for Mac</p>
            {/* Toolbox-first since the 2026-11 pivot. "Mac" and "menu bar"
                carry the heading weight now; the MacBook Pro brightness query
                is served by the display section's h2 and /how-it-works/. */}
            <h1>
              30 Mac tools.
              <br />
              <span className="hl">One menu-bar icon.</span>
            </h1>
            <p className="subtitle">
              Keep Awake, Focus, clipboard tools, AI usage and a scratchpad
              are free. Pro adds screenshots with markup, an extra Dock,
              per-app volume and an XDR brightness boost for MacBook Pro.
            </p>
            <div className="cta-row">
              <a className="app-store-link" href={APP_STORE_URL} aria-label="Download on the Mac App Store">
                <img
                  className="app-store-badge"
                  src="/download-on-mac-app-store.svg"
                  alt="Download on the Mac App Store"
                  width={156}
                  height={40}
                />
              </a>
              <ScrollLink targetId="tools" className="cta cta-secondary">
                See the tools
              </ScrollLink>
            </div>
            <ul className="hero-meta">
              <li>16 tools free, no time limit</li>
              <li>Any Mac with macOS 15.6 or later</li>
              <li>No account</li>
            </ul>
          </div>
          <MenuShot />
          </div>
        </section>

        {/* ---- The film: right under the hero, as on the maintainer's other
            sites. Heading and chapters left of it on wide screens; on a phone
            the film comes straight after the heading. ---- */}
        <section className="block" id="film">
          <div className="film">
            <div className="section-head film-head">
              <h2>MaxCandela in {FILM.seconds} seconds</h2>
              <p className="section-sub">
                Narrated, with captions on the picture, so it works with the
                sound off too.
              </p>
            </div>
            <FilmPlayer src={FILM.src} poster={FILM.poster} length={FILM.length} />
            <ol className="film-chapters">
              {FILM.chapters.map((c) => (
                <li className="tool" key={c.at}>
                  <span className="film-at" aria-hidden="true">{c.at}</span>
                  <div>
                    <h3>{c.title}</h3>
                    <p>{c.text}</p>
                  </div>
                </li>
              ))}
            </ol>
          </div>
        </section>

        {/* ---- Tools (free) ----
            Three short columns instead of one long definition list: the old
            13 rows of full sentences were most of the page's height. */}
        <section className="block" id="tools">
          <div className="section-head">
            <h2>Everyday Mac utilities, free</h2>
            <p className="section-sub">
              No account, no permission prompts, no time limit.
            </p>
          </div>
          <ul className="tool-list">
            {TOOLS.map((t) => (
              <li className="tool" key={t.title}>
                <h3>{t.title}</h3>
                <p>{t.text}</p>
              </li>
            ))}
          </ul>
        </section>

        {/* ---- System ----
            Same shape as the widgets below. Both pictures show the app's own
            sample figures: the menu is a capture, the widget is drawn from
            the extension's view code. */}
        <section className="block" id="system">
          <div className="section-head">
            <h2>Your Mac’s numbers, where you want them</h2>
            <p className="section-sub">
              In the System menu, up in the menu bar, or on a widget.
            </p>
          </div>
          <div className="widgets">
            <ul className="widget-list">
              {SYSTEM.map((s) => (
                <li className="tool" key={s.title}>
                  <h3>{s.title}</h3>
                  <p>{s.text}</p>
                </li>
              ))}
            </ul>
            <div className="system-shots">
              <img
                src="/system-menu-1x.webp"
                srcSet="/system-menu-1x.webp 1x, /system-menu-2x.webp 2x"
                width={SYSTEM_MENU_WIDTH}
                height={SYSTEM_MENU_HEIGHT}
                alt="MaxCandela’s System menu: CPU, memory, swap, disk, battery, battery health with its cycle count and uptime, then Show in Menu Bar and Show Local IP."
                loading="lazy"
                decoding="async"
              />
              <img
                src="/system-widget-1x.webp"
                srcSet="/system-widget-1x.webp 1x, /system-widget-2x.webp 2x"
                width={344}
                height={344}
                alt="The large System widget: rings for CPU, memory, free disk space and battery, with battery health and uptime below them."
                loading="lazy"
                decoding="async"
              />
            </div>
          </div>
        </section>

        {/* ---- Widgets ----
            The list left, the widgets themselves right. One picture, with
            nothing around it, so it sits on the page like the hero's menu. */}
        <section className="block" id="widgets">
          <div className="section-head">
            <h2>Widgets for your desktop and Notification Center</h2>
            <p className="section-sub">
              With buttons that work where they sit. Control-click the
              desktop, choose Edit Widgets, then MaxCandela.
            </p>
          </div>
          <div className="widgets">
            <ul className="widget-list">
              {WIDGETS.map((w) => (
                <li className="tool" key={w.title}>
                  <h3>{w.title}</h3>
                  <p>{w.text}</p>
                </li>
              ))}
            </ul>
            <img
              className="widgets-shot"
              src="/widgets-1x.webp"
              srcSet="/widgets-1x.webp 1x, /widgets-2x.webp 2x"
              width={WIDGETS_WIDTH}
              height={WIDGETS_HEIGHT}
              alt="MaxCandela’s widgets: Switches with tiles for Boost, Keep Awake, Extra Dim, Hide Icons, Dim Windows and Extra Dock; Timer and Focus counting down, with their buttons; World Clock; AI Usage with a Claude plan’s limits; System; and Currency with a dollar in euros, yen and pounds."
              loading="lazy"
              decoding="async"
            />
          </div>
          <p className="list-note">
            The widgets cost nothing extra. A switch for a Pro tool needs Pro,
            as in the menu.
          </p>
        </section>

        {/* ---- Pro tools ---- */}
        <section className="block" id="pro">
          <div className="section-head">
            <h2>Pro adds the Mac apps you’d otherwise buy one at a time</h2>
            <p className="section-sub">
              Free for 14 days, then $14.99 once or $1.99 a month.
            </p>
          </div>
          <ul className="tool-list">
            {PRO_TOOLS.map((t) => (
              <li className="tool" key={t.title}>
                <h3>{t.title}</h3>
                <p>{t.text}</p>
              </li>
            ))}
          </ul>
          <p className="list-note">
            Screenshot, Copy Text and Scan QR Code ask for Screen Recording the
            first time you use them. App Volume asks for System Audio
            Recording (the sound is adjusted live, never recorded), Bluetooth
            for Bluetooth, Next Meeting for your calendar. Nothing asks at
            launch.
          </p>
        </section>

        {/* ---- Display: the boost shown, the display tools, the live demo ----
            One section now; it used to be three (a trio, a before/after with
            its own heading, and a boxed demo card). */}
        <section className="block" id="display">
          <div className="section-head">
            <h2>Make your MacBook Pro screen brighter than macOS allows</h2>
            <p className="section-sub">
              An XDR panel can sustain around 1,000 nits; macOS holds everyday
              content at 500–600 indoors. Drag the slider: the left is the normal cap,
              the right is the same desktop with the boost on. A picture can’t
              record backlight, so the left side is darkened to match those figures.
            </p>
          </div>
          <BeforeAfter
            before={COMPARE_NORMAL}
            after={COMPARE_BOOSTED}
            width={COMPARE_WIDTH}
            height={COMPARE_HEIGHT}
            beforeLabel="Now"
            afterLabel="With MaxCandela"
            beforeAlt="MacBook Pro XDR display at the normal macOS brightness cap"
            afterAlt="The same MacBook Pro desktop with MaxCandela’s boost on and its menu open"
            // Lazy since 2026-12-14: measured at 1728×962, the page's LCP is
            // the hero <h1> (156 ms) and this slider starts ~2,800 px down.
            // Eager + fetchPriority=high made React preload both images in
            // <head>, competing with the first screen for nothing.
            lazy
          />

          <div className="demo" id="demo">
            <div className="demo-text">
              <h3>Try the boost on this page</h3>
              <p>
                On a MacBook Pro XDR display, this page can brighten itself in
                your browser. The app does the same for the whole screen.
              </p>
            </div>
            <div className="demo-control">
              <button
                className={`toggle toggle-big ${enabled ? 'toggle-on' : ''}`}
                onClick={toggle}
                disabled={supported !== true || isMac !== true}
                aria-pressed={enabled}
                // Ties the button to why it is (un)available — a disabled
                // button with no description gives a screen reader no reason.
                aria-describedby={status.note ? 'demo-status demo-note' : 'demo-status'}
              >
                <span className="toggle-dot" aria-hidden="true" />
                {enabled ? 'Boost on, press to restore' : 'Try the boost'}
              </button>
              <div id="demo-status" className={`status ${status.cls}`} role="status">
                <span className="status-dot" aria-hidden="true" />
                {status.text}
              </div>
              {status.note && <p id="demo-note" className="demo-fineprint">{status.note}</p>}
              {enabled && unlocker?.error && (
                <p className="diag">{unlocker.error}</p>
              )}
            </div>
          </div>

          <ul className="feature-list">
            {FEATURES.map((f) => (
              <li className="feature" key={f.title}>
                <h3>
                  {f.title}
                  {f.tier && <span className="tier">{f.tier}</span>}
                </h3>
                <p>{f.text}</p>
              </li>
            ))}
          </ul>
        </section>

        {/* ---- Pricing ----
            Two cards, not three: Monthly and Lifetime unlock the same thing,
            so they share one card and one list. */}
        <section className="block pricing" id="pricing">
          <div className="section-head">
            <h2>Pricing: 16 tools free, all 30 for $14.99 once</h2>
          </div>
          <div className="price-cards">
            <div className="price-card">
              <h3>Free</h3>
              <p className="price">$0</p>
              <ul>
                <li>The 15 everyday tools above</li>
                <li>Extra Dim</li>
                <li>Desktop widgets</li>
                <li>No time limit, no account</li>
              </ul>
              <a className="cta cta-secondary" href={APP_STORE_URL}>
                Download free
              </a>
            </div>
            <div className="price-card price-card-pro">
              <h3>Pro</h3>
              <p className="price">
                $14.99<span className="price-per"> once</span>
              </p>
              <p className="price-alt">or $1.99 a month, cancel anytime</p>
              <ul>
                <li>Everything in Free</li>
                <li>The 12 Pro tools</li>
                <li>XDR brightness boost and Warmth</li>
                <li>Free for 14 days</li>
                <li>Every Mac on your Apple ID</li>
              </ul>
              <a className="cta cta-primary" href={APP_STORE_URL}>
                Start free trial
              </a>
            </div>
          </div>
          <p className="pricing-fineprint">
            Purchases via Apple. Requires macOS 15.6+; the brightness boost
            also needs an HDR/XDR display (MacBook Pro 14″/16″ with a Liquid
            Retina XDR display, or Pro Display XDR), so check it works on yours
            during the trial. Subscriptions renew monthly and can be cancelled
            anytime in App Store → Subscriptions; payment is charged to your
            Apple Account. See our{' '}
            <Link href="/terms/">Terms of Use</Link> and{' '}
            <Link href="/privacy/">Privacy Policy</Link>.
          </p>
        </section>

        {/* ---- FAQ ---- */}
        <section className="block faq" id="faq">
          <div className="section-head">
            <h2>Questions about the tools, the brightness boost and pricing</h2>
          </div>
          <div className="faq-list">
            {FAQS.map((f) => (
              <details key={f.q}>
                <summary>{f.q}</summary>
                <p>{f.a}</p>
              </details>
            ))}
          </div>
          {/* The only in-body links to the deep pages. Footer-only links give a
              crawler almost nothing to weigh, and /support/ is the page most
              likely to answer a search that lands here. */}
          <p className="faq-more">
            Want the full explanation of the boost? Read{' '}
            <Link href="/how-it-works/">
              how to make your MacBook screen brighter than max
            </Link>{' '}
            — why macOS caps it, and why a bright wallpaper can’t fix it. Still
            stuck? Our <Link href="/support/">support guide</Link> covers
            troubleshooting, subscriptions and promo codes. More guides:{' '}
            <Link href="/xdr-brightness-measurements/">what we measured at full XDR brightness</Link>,{' '}
            <Link href="/macbook-pro-screen-dim/">why a MacBook Pro screen looks dim</Link>,{' '}
            <Link href="/make-mac-screen-darker/">going darker than the lowest brightness</Link>{' '}
            and <Link href="/keep-mac-awake/">keeping a Mac awake</Link>. Weighing another
            app? Compare{' '}
            <Link href="/betterdisplay-alternative/">MaxCandela vs BetterDisplay</Link>,{' '}
            <Link href="/vivid-alternative/">vs Vivid</Link> and{' '}
            <Link href="/brightintosh-alternative/">vs BrightIntosh</Link>.
          </p>
        </section>
      </main>

      <SiteFooter />
    </div>
  );
}

// Structured data for the home page. Deliberately no `aggregateRating`: the
// App Store listing has 0 ratings, and Google's review-snippet policy forbids
// aggregating another site's ratings anyway. That means no Software App rich
// result until real first-party reviews exist — the block is entity data for
// Google, Bing and AI answer engines, not a rich-result play.
const homeSchema = {
  '@context': 'https://schema.org',
  '@graph': [
    // The film under the hero, for video results: the file on this site.
    {
      '@type': 'VideoObject',
      name: `MaxCandela in ${FILM.seconds} seconds`,
      description:
        'How MaxCandela works: a menu-bar icon with a toolbox behind it, free tools, widgets, and Pro with an XDR brightness boost for MacBook Pro.',
      thumbnailUrl: `${SITE_URL}${FILM.poster}`,
      contentUrl: `${SITE_URL}${FILM.src}`,
      uploadDate: '2026-12-26',
      duration: `PT${FILM.seconds}S`,
      inLanguage: 'en',
    },
    {
      '@type': 'SoftwareApplication',
      '@id': `${SITE_ORIGIN}#app`,
      name: SITE_NAME,
      applicationCategory: 'UtilitiesApplication',
      operatingSystem: 'macOS 15.6 or later',
      url: SITE_ORIGIN,
      image: `${SITE_URL}/og.png`,
      screenshot: `${SITE_URL}/compare-boosted-2480.webp`,
      // The machine-readable link between the site and the store listing —
      // the listing's sellerUrl already points back here.
      downloadUrl: APP_STORE_URL,
      installUrl: APP_STORE_URL,
      // The store listing identifies this app. The source repository is not
      // linked anywhere on the site (Daniel's call, 2026-12-14: it leads to a
      // personal account); the pages only say the code is public under MIT.
      sameAs: [APP_STORE_URL],
      // Stated so an engine answering "will it work on my Mac?" has the real
      // answer: the tools run anywhere, the boost needs an XDR display.
      softwareRequirements:
        'macOS 15.6 or later. The brightness boost needs a display with HDR headroom: MacBook Pro 14″/16″ with Liquid Retina XDR, or Pro Display XDR.',
      publisher: { '@id': `${SITE_ORIGIN}#organization` },
      author: { '@id': DEVELOPER_ID },
      description:
        'MaxCandela is a menu-bar toolbox for Mac. Free: Keep Awake, a timer, focus sessions, break reminders, clipboard tools, a scratchpad, a color picker, generators including QR codes, a currency converter, world clocks, a month calendar, a sound switcher, a system read-out, AI usage, desktop icon and notch hiding, Extra Dim, and desktop widgets. Pro: screenshots with markup, text and QR code capture from the screen, a clipboard manager, a file shelf, per-app volume, Bluetooth quick-connect, background window dimming, an extra Dock, hidden menu-bar icons, Shortcuts, next meeting, and display tools including an XDR brightness boost for MacBook Pro.',
      // The app itself is free to download and the free tools are free to
      // keep; the two Offers below are the optional Pro unlock.
      isAccessibleForFree: true,
      // `category: In-app purchase` matters: the App Store listing is Free, so
      // a bare $9.99 Offer contradicted the page it links to.
      offers: [
        // The download itself — free, as the listing says. First, so a reader
        // of the graph sees the app's own price before the optional unlocks.
        {
          '@type': 'Offer',
          name: 'Download',
          price: '0',
          priceCurrency: 'USD',
          availability: 'https://schema.org/InStock',
          url: APP_STORE_URL,
        },
        {
          '@type': 'Offer',
          name: 'Lifetime',
          price: '14.99',
          priceCurrency: 'USD',
          category: 'In-app purchase',
          availability: 'https://schema.org/InStock',
          url: APP_STORE_URL,
        },
        {
          '@type': 'Offer',
          name: 'Monthly',
          price: '1.99',
          priceCurrency: 'USD',
          priceSpecification: {
            '@type': 'UnitPriceSpecification',
            price: '1.99',
            priceCurrency: 'USD',
            billingDuration: 'P1M',
          },
          category: 'In-app purchase',
          availability: 'https://schema.org/InStock',
          url: APP_STORE_URL,
        },
      ],
    },
    {
      // Google fully retired the FAQ rich result on 2026-05-07, so this earns
      // nothing in Google's SERP. Kept — not removed — because it accurately
      // describes questions the page really answers, for whatever non-Google
      // consumers read it, at ~2 KB. Do not add FAQPage to another page
      // expecting a SERP gain, and do not claim an AI-citation benefit: no
      // AI provider has confirmed one. For a genuine user-submitted Q&A page
      // the live type is QAPage, not this.
      '@type': 'FAQPage',
      '@id': `${SITE_ORIGIN}#faq`,
      mainEntity: FAQS.map((f) => ({
        '@type': 'Question',
        name: f.q,
        acceptedAnswer: { '@type': 'Answer', text: f.a },
      })),
    },
  ],
};
