# CLAUDE.md — MaxCandela

Guidance for Claude Code (and humans) working in this repository.

**Keep this file under 40,000 characters** (`wc -m CLAUDE.md`; aim for 30,000).
All of it is loaded into every session, and Claude Code warns above that. It
holds the rules, the map and what is open. Measurements, reasons and finished
work go in `docs/notes/`: when something is done, move its text there and leave
at most a line here.

## Where the detail is

**Read the matching file before changing that area.** Most of what is in them
was learnt the hard way, and says what not to "simplify" back.

| Before you touch | Read |
|---|---|
| the boost, the heat guard, Extra Dim, Warmth, Options, `maxcandela://` links and Shortcuts actions | `docs/notes/brightness.md` |
| a tool, the menu layout, Search Tools, the Extra Dock | `docs/notes/tools.md` |
| AI Usage, Claude Code figures, Claude plan limits, Gemini sign-in | `docs/notes/ai-usage.md` |
| the desktop widgets | `docs/notes/widgets.md` |
| the site, SEO, cookie consent, GA4, RevenueCat | `docs/notes/web.md` |
| an App Store build, upload, screenshots, version numbers, offer codes | `docs/notes/release.md` |
| DEBUG flags, how a build was smoke-tested and what was seen | `docs/notes/testing.md` |
| the macOS app, file by file | `docs/notes/architecture.md` |
| anything that looks odd: it may be a past fix | `docs/notes/history.md` |

Also: `docs/boost-coverage.md` (Macs the boost can't reach),
`docs/app-store-listing.md` (store texts), `docs/app-review-reply.md`.

Code comments cite this file by section name. "The boost mechanism", "Thermal
handling", "Verifying a brightness change", "No glows", "Conventions" and
"Gotchas" are still here; "Beyond the boost", "Widgets" and "Smoke test of
2.1.6" moved to the files above with their names unchanged.

## Working agreements

- **Do not commit.** The maintainer commits personally; Claude prepares changes
  and verifies builds/tests, then stops. (Standing instruction from 2026-07-18.)
- **The repo is public**, this file and `docs/` included. Never put offer codes
  or secret keys in it.
- **Pushing to `main` with changes under `apps/web/**` deploys the site.**
- **App Store Connect versions are named "V<version>+<build>"** ("V2.1.15+35"),
  shown to customers verbatim. Daniel's naming, on purpose: do not "correct" it.

## What this project is

MaxCandela raises a Mac display's usable brightness beyond the SDR ceiling by
lighting up the display's **Extended Dynamic Range (EDR)** headroom, like Vivid
or BetterDisplay's boost, built from scratch. macOS only; the target hardware
is MacBook Pros with XDR panels. Since 2026-11-21 the app is a **menu-bar
toolbox** and the boost is one of its 29 tools (15 free, 14 Pro); the repo has
  a 30th, Currency (free), in no build yet.

- **`apps/macos/`** — native menu-bar app, Swift + AppKit + Metal, built with
  **Swift Package Manager**. XcodeGen generates the Xcode project for the App
  Store build (`project.yml`; the `.xcodeproj` is gitignored). The widgets
  exist only in Xcode builds.
- **`apps/web/`** — Next.js 16 site (App Router, TypeScript, static export) with
  a live boost demo in the home page's `#demo` row.
- **`scripts/`** — shared tooling: icons, screenshots, bundling, smoke tests.

**Clicking the ☀️:** on a new install a single click opens the menu. Installs
from before the toolbox keep click = toggle the boost, double-click or
right-click = menu; Options ▸ "Clicking the Icon Toggles the Boost" switches
either way (`resolveClickBehaviour`). On a display with no EDR headroom a click
**always opens the menu**: App Review rejected a build where the menu was
right-click-only and a MacBook Air hit a dead end. Choosing "Turn Boost On"
there explains that no boost is available instead of faking an on-state. There
is deliberately **no boost slider**: the toggle always targets the panel's
maximum.

## Business model / App Store

Free download on the Mac App Store, 14-day full trial, then in-app purchase:

- `com.maxcandela.pro.lifetime` — non-consumable, **$14.99**
- `com.maxcandela.pro.monthly` — auto-renewable subscription, **$1.99/month**
  (from 2026-12-24; whoever subscribed before keeps $0.99)

Purchases are per Apple Account ("one purchase, all your Macs"; per-device
licensing is not possible on the Mac App Store). `StoreManager.currentState()`
(StoreKit 2) is the only source of truth for the licence.

- **The trial starts at download, not first open. Settled, do not re-open.** The
  clock is the receipt's original purchase date (`AppTransaction.shared`), with
  the first-launch date in UserDefaults as fallback for dev builds.
- **Pro** = turning the boost on, Warmth and the Pro tools (`ProGate`). The free
  tools and Extra Dim are never gated, and neither is turning the boost **off**
  or quitting.
- **A saved boost comes back only after the licence check**:
  `MenuBarController.enforceLicense()` first, then `resumeIfStillWanted()`, which
  also weighs the battery and app holds. Restoring it at launch without that was
  a total paywall bypass (2026-07-27).
- Restore Purchases stays visible in every licence state (Guideline 3.1.1).
- **Never write "M1 or newer"** about the boost: an M1 or M3 MacBook Air has no
  XDR panel. The copy lives in `SupportMessages`; a test guards it.
- No price words in a screenshot caption; "free" counts (Guideline 2.3.7).

## Brightness — read before touching it

macOS caps **SDR** content at ~500–600 nits and keeps backlight headroom for
**HDR**. EDR exposes it:

- `NSScreen.maximumExtendedDynamicRangeColorComponentValue` — the *current*
  headroom as a multiple of SDR white (1.0). **Dynamic** (ambient light,
  battery, heat, brightness): poll it, never cache it.
- `maximumPotentialExtendedDynamicRangeColorComponentValue` — the theoretical
  maximum. For UI copy only, never for clamping.
- A layer needs `wantsExtendedDynamicRangeContent`, `.rgba16Float` **and** an
  extended-linear colour space. Miss one and values above 1.0 clip to white.

### The boost mechanism

**macOS compensates SDR pixels downward while EDR content is on screen**, so EDR
alone brightens nothing. Two parts do the job together:

1. **EDR trigger** — a ~4×4 px click-through window in a corner of each boosted
   screen (`EDROverlayWindow`) renders EDR white and keeps headroom engaged.
2. **Gamma lift** — `GammaController` scales every SDR pixel into that headroom
   with display transfer tables (`CGSetDisplayTransferByTable`; values above
   1.0 work, verified on hardware).

Two rules keep the colours right:

- Tables hold *gamma-encoded* values: a luminance multiply of S needs a gain of
  **S^(1/2.2)**. Multiplying by S washes the picture out.
- Never replace the calibration: read the display's ColorSync tables once,
  before the first lift, and scale those.

Gamma changes are per process and restore themselves when it exits. Every
display the boost is not driving sits at `idleScale` (Extra Dim, 0.2 to 1.0)
plus Warmth, which only ever lowers channels. Capture-and-remap
(ScreenCaptureKit) is the escalation path and is not built. `DisplayServices`
and `CoreDisplay` are private: do not ship them without a reason written here.

### Thermal handling

The store app **cannot control fans** (SMC needs root, which the sandbox forbids), so
shedding our own heat is the only lever. `ThermalMonitor` takes the lowest
ceiling of three axes: `exposure` (a model of panel heat, the only one that
sees the boost's own heat), `ChassisTemperature` (battery sensor) and
`ProcessInfo.thermalState`.

- **`thermalState` alone does not work**: it stayed `.nominal` through a 4.0×
  boost, because it tracks the chip and the heat is in the panel.
- **The ceiling is proportional, not stepped. Do not simplify that back**: a
  stepped one pulsed on hardware every ~25 minutes.
  `testClosedLoopSettlesInsteadOfPulsing` guards it.
- **`engagesEDR: false` is what sheds heat.** Dimming by gamma alone leaves the
  panel in HDR mode, still heating. The gamma fade must land *before* the
  triggers come down, or lifted pixels clip to white.

### Non-negotiable safety rules

- **Always clamp the live boost to the current headroom**, and re-clamp whenever
  it changes. That value is the OS's thermal and power ceiling.
- **Instant kill path:** disabling the app tears down overlays and restores
  native brightness at once. We change no persistent system state, so "quit ==
  back to normal" must always hold.
- Never bypass thermal throttling. If the OS lowers headroom, follow it down.

### Verifying a brightness change

Unit tests can't see the backlight. Run the app on EDR hardware, log
`maximumExtendedDynamicRangeColorComponentValue` before and after, and confirm
that the clamp holds, the screen visibly brightens, and switching off restores
it instantly. Do this before claiming it works. `scripts/smoke/gamma.swift`
reads the live gamma table from another process (1.8779 = a 4.0× boost).

## The macOS app

Everything is in `apps/macos/Sources/MaxCandela/`; the file-by-file version is
`docs/notes/architecture.md`.

| Part | Files |
|---|---|
| Menu, click rules, licence enforcement | `MenuBarController`, `StayOpenMenu`, `MenuGroups`, `MenuSearch`, `MenuSearchPanel`, `AppMenu` |
| Boost | `BrightnessController` (0.25 s headroom poll, 30 Hz fades), `GammaController`, `EDROverlayWindow`, `MetalRenderer`, `DisplayManager` |
| Holding it back | `ThermalMonitor`, `ChassisTemperature`, `PowerMonitor`, `KnownIssues` |
| Links and Shortcuts | `BoostAutomation`, `BoostIntents` |
| Money and counting | `StoreManager`, `ConversionTracker` (RevenueCat, a ledger only), `Analytics` (GA4, off in DEBUG), `ReviewPrompt` |
| Tools | `Tools/`, one `MenuTool` per menu row |
| Widgets | `WidgetFeed`, `WidgetSwitchBoard`, `WidgetShared/` (in both targets), `apps/macos/WidgetExtension/` |

Boost flow: toggle → `BrightnessController` → `targetScale(requested,
currentHeadroom)` on every poll → trigger brightness and gamma lift, faded, per
display. Headroom figures are **per display**; never collapse them into one.

**Adding a tool** = one file in `Tools/` + an entry in `MenuBarController.tools`
+ a group in `MenuGroup` (a test fails without one). Public API only, no
persistent system state, pure logic split out and tested. Avoid new
entitlements. A tool that can't work here returns `isSupported == false`
rather than failing silently: Window Snapping is hidden in every sandboxed
build, Hide Menu Bar Icons on macOS 27+ when sandboxed. Then update the site's
counts, the listing and the screenshots.

- **A row that switches, chooses, starts or copies is marked `.stayingOpen()`**:
  the menu stays open and the row updates it in place. Never mark one that opens
  a window, dialog, prompt, app or website; a dialog reached from a marked row
  goes through `StayOpenMenu.closeFirst` (`tools.md`, "The menu stays open").
- **CPU temperature, fan speed and the fan slider (`SMCSensors`, `FanControl`,
  `FanHelper`, which runs as root) exist only in SwiftPM builds**
  (`#if SWIFT_PACKAGE`): the SMC call format is not public API and the sandbox
  refuses it. Keep it out of the Xcode build and out of the store text.
  `scripts/local-app.sh` puts that app and the widgets together, with a Fans
  widget, for this Mac only; its flag `MAXCANDELA_FANS` never goes into a
  store build (`widgets.md`, "Fans").
- `AppMenu` is an invisible main menu. **Not unused UI**: without its Edit menu,
  ⌘C/⌘V are dead in every dialog.
- `ProGate` is the one licence question for tools. Each Pro tool stands down
  when the licence lapses.
- **File Shelf never chooses a save location itself** (Guideline 2.4.5(i)
  rejection). Do not bring back `files.downloads.read-write` or a default folder.
- **Extra Dock tracks its own mouse presses**; do not go back to
  `isMovableByWindowBackground`.
- **AI Usage** uses documented APIs only, keeps keys in the Keychain and sends
  each one only to its own provider. Keychain reads must never prompt.
- **Widgets:** never rename a `WidgetShare.Kind`; a timeline is a handful of
  pictures, never one per minute; don't use `openAppWhenRun` for a press.

## The web app

**The same SDR compensation applies in a browser**, so a hidden HDR video does
nothing visible. The boost is a fullscreen EDR-white video over the page with
`mix-blend-mode: multiply` and `pointer-events: none`, which lifts the page's
own pixels. It covers the browser window only.

- **Priming:** on a capable Mac the clip always plays at 2×2 px in a corner, so
  the toggle is instant. Never `display: none` it while priming.
- The video lives in `components/BoostProvider.tsx` in the root layout, so
  **internal links must use `next/link`**: a plain `<a>` reloads the page and
  blinks the boost off.
- **No glows in the CSS**: no `box-shadow` halos or `radial-gradient` washes.
  Under the boost they read as light bleed.
- The clips are `public/hdr/white-pq-1600.mp4` (HEVC) and `white-hlg.webm`,
  made by `scripts/generate-hdr-video.sh`.
- In `BrightnessUnlocker`, keep error state and callbacks out of the effect's
  dependency array: a failed `play()` would retry forever.
- **Every page uses `pageMetadata()`** (`lib/metadata.ts`). A page that omits
  `alternates` or `openGraph` inherits the home page's, canonical URL included.
  New routes also go in `app/sitemap.ts`, whose dates come from git: never
  `new Date()`.
- `SITE_URL` lives in `lib/site.ts`; Next rejects exporting it from the layout.
- **No `aggregateRating`** in the structured data, and no personal name on the
  site: the author is Nelera.
- **No link to a competitor's site.** Claims about one are sourced and dated in
  the page's header comment; re-check them before an edit.
- `lib/consent.ts` is the only loader of AdSense, switched off since 2026-12-14
  (`ADSENSE_ENABLED`). Flip it together with the sentence in `/privacy`.
- A change to what the app or site collects also changes `/privacy` and the App
  Store privacy label.
- After a menu change: `scripts/make-app-screenshots.sh`, then
  `scripts/optimize-web-images.sh`, then the image size in `MenuMock.tsx` and
  the margin of `.menu-shot`.

## Build / run / test

```bash
# macOS app (from apps/macos/)
swift build                 # debug
swift run MaxCandela        # launch it (pkill -x MaxCandela first, or two ☀️)
swift test                  # 463 tests in 26 files; nearly all pure logic
swift build -c release

# Web app (from apps/web/)
npm install
npm run dev                 # http://localhost:3000
npx tsc --noEmit            # safe while dev is serving
npm run lint
npm run build               # static export → out/  (NOT while dev runs)
```

CI (`.github/workflows/ci.yml`) runs the same checks on pushes to `main` and
`dev`; `deploy-web.yml` publishes the site.

**DEBUG runs unlock Pro by themselves.** `MAXCANDELA_FORCE_TRIAL=3`, `=expired`
or `=trial` fakes a licence state; `MAXCANDELA_FORCE_PAYWALL=1` does *not* force
a paywall, it runs the real licence code. All flags: `docs/notes/testing.md`.

**App Store build** (full steps in `docs/notes/release.md`): raise version *and*
build in `project.yml` and `Resources/Info.plist`, always together (2.1.16 is
36, so next is 2.1.17 (37)); run `xcodegen generate` before every archive;
check that `GAApiSecret` is in the archive. Ask Daniel before any upload or
submission.

## Conventions

- Shipping target **macOS 15.6** (Info.plist and `project.yml`). `Package.swift`
  stays at macOS 14 for dev: `.v15` would force Swift 6 strict concurrency.
  Anything newer than 14 needs an `#available` guard (process taps 14.2, the
  offer-code sheet 15.0, `purchase(confirmIn:)` 15.2).
- Swift 5.9, public frameworks. Flag any private API in this file first.
- AppKit, not SwiftUI, for the menu bar and overlay windows (`NSWindow`). The
  widgets are SwiftUI. Activation policy is `.accessory`: no Dock icon.
- Match the existing file structure and comment density. One responsibility per
  file. Keep the kill switch intact in any change to the overlay path.
- No force-unwrap on `MTLCreateSystemDefaultDevice()`: degrade gracefully.
- The RevenueCat SDK version is the same in `Package.swift` and `project.yml`,
  and never below 5.100.0.

## Current status (2026-12-26)

**Live on the App Store: 2.1.6 (26)**, 27 tools, 0 ratings. **In review: 2.1.16
(36)**, submitted 2026-12-26 at 5:36 AM with the App Store video, and the
repo's version. It brings AI
Usage, the Extra Dock, Search Tools, the widgets, the pinnable System figures,
Currency and the menu that stays open. It replaced 2.1.15 (35); 27 to 35 will
never ship. Never attach the wrongly numbered 2.1.9 (30).
`docs/notes/release.md` has the full table.

A fix you can't see is usually a build older than the fix: check
`defaults read /Applications/MaxCandela.app/Contents/Info CFBundleShortVersionString`.

### Open

- [ ] **Product Hunt: scheduled for January 5, 2027, 12:01 AM Pacific
      (5:01 PM in Korea)**, moved from December 24 on 2026-12-22. Launch
      1367492. Check that its copy still fits 2.1.16 (30 tools); **if Apple has not approved it by the
      evening of January 4 (Korea), move the launch.** The five Lifetime codes
      in the first comment work in every country and expire January 31, 2027.
      Its video is on the "Nelera Team" YouTube channel
      (https://youtu.be/7A4MLrX0i0Q). Never ask for upvotes.
- [ ] **When 2.1.16 is live:** check that RevenueCat error 7934 has stopped and
      the dev Mac's Lifetime purchase shows up (`release.md`). The site already
      describes 2.1.14's features as out (Daniel, 2026-12-23, before the approval);
      its `#system` section describes 2.1.15 (merged the same day).
- [ ] **YouTube, and so Product Hunt, still has the 29-tool film.** The new one
      (2026-12-26, 30 tools) is on the site and in the maintainer's "MaxCandela
      website video" folder with its upload text; the Short was not remade. The
      App Store video is a different one and is in review with 2.1.16
      (`release.md`, "App Store preview").
- [ ] **January 2027: posts** on r/macapps (was about January 5, now Product
      Hunt's day: pick another; read its rules first), Show HN (about January 12), then GeekNews Show GN (in Korean; no
      posts by an AI agent). About a week apart, from Daniel's own accounts,
      only once 2.1.16 is live. Claude can draft the texts.
- [ ] **AI Usage has never run against a real account**, and Claude plan limits'
      Turn On has never been clicked in a sandboxed build (`ai-usage.md`).
- [ ] **The heat guard's battery sensor is silent on macOS 27.3.1**:
      `ChassisTemperature.current()` is nil, the key is gone. The other two
      axes still work (`brightness.md`, "Battery temperature").
- [ ] **Widgets:** nobody has clicked a fan button on a placed Fans widget, or a
      Switches tile or a refresh button on a *placed* widget (`widgets.md`).
- [ ] **Google verification for the Gemini sign-in.** Until then users see the
      "unverified app" screen, and only 100 accounts can ever use it
      (`ai-usage.md`).
- [ ] **Search Console:** resubmit the sitemap, read Page Indexing, Request
      Indexing on the four guides (the three comparison pages and
      `/how-it-works/` were done by Daniel on 2026-12-23); compare `/how-it-works/`'s position and CTR in mid-January
      (`web.md`).
- [ ] **AdSense: re-apply later** (Daniel, 2026-12-14: "wait a bit"), once the
      guides earn impressions. Then turn the flag on, fix `/privacy`, and add
      Google's certified consent message for the EEA/UK (`web.md`).
- [ ] **Reviewer copies are offer codes** (promo codes for in-app purchases
      ended 2026-03-26). Two batches: one for the US, Japan and South Korea
      only, expiring January 1, 2027, and one for every country, expiring
      January 31, 2027 (`release.md`, "Codes").
- [ ] **Privacy label and translations:** the label needs the newer data types
      reviewed; the six translated listings need a fluent reader.
- [ ] **Name and icon** are still "maximum brightness" on a toolbox. Daniel's
      call; renaming costs the domain, the ranking and the store identity.

Unverified on hardware: Pause Boost on Battery, the warmth schedule and Boost
Only In (unit tests only); the boost on an external HDR display, on M5 Pro / M5 Max
(reported broken by Apple's own bug, hence `KnownIssues`) and on PROLED XDR.

Keep this list current as work lands.

## Gotchas

**macOS app**

- **The EDR trigger is drawn at 30 Hz, never at the display's own rate**
  (`MetalRenderer.frameRate`). At 120 Hz `nextDrawable()` starved the main
  queue: `DispatchQueue.main` and main-actor `Task`s ran up to 12 s late.
- Never apply gamma as hard table swaps in a loop: each one flickers. Fade with
  the 30 Hz animator, and debounce `didChangeScreenParametersNotification` (our
  own EDR engagement fires it).
- Overlay windows must be click-through, at a high window level and on all
  Spaces, or they steal input or vanish in full screen.
- **An open menu runs the run loop in event-tracking mode.** A plain
  `scheduledTimer` never fires: use `.common` modes. If the menu was opened from
  a main-queue block, main-queue and main-actor work also waits until it closes,
  so open it from an event or a timer. `refresh()` is a hot path while it is open.
- **Never call `runModal()` from `DispatchQueue.main.async` or a `Task`**: the
  main queue stops until the dialog closes, and widget presses go unheard. Use
  `RunLoop.main.perform(inModes: [.default])` or a timer (`widgets.md`, "A
  dialog used to deafen the widgets").
- `NSWindow`'s `screen:` initializer traps in Swift subclasses on newer macOS.
  Use `init(contentRect:styleMask:backing:defer:)` with global coordinates.
- **A tracking area owned by a plain NSObject** needs `@objc(mouseEntered:)`
  (and `mouseExited:`, `mouseMoved:`). A bare `@objc func mouseEntered(with:)`
  crashes on the first hover.
- **`defaults write com.maxcandela.MaxCandela …` edits the installed store app's
  container**, so it changes Daniel's real settings. `swift run` reads
  `~/Library/Preferences/MaxCandela.plist`; an unsandboxed Xcode build
  reads `~/Library/Preferences/com.maxcandela.MaxCandela.plist`. Write by file path.
- **`xcodebuild` registers what it builds with Launch Services**, widgets
  included, so a stray build poses as the store app's widgets. If it isn't
  going to be archived: `pluginkit -r <…>.appex`, `lsregister -u <…>.app`,
  delete the product.
- A bare SwiftPM binary is not a bundle: no Info.plist, no Launch at Login, no
  Calendar access, no "Redeem Code…" sheet, no widgets. Test redemption only in
  the store copy.
- **A `dist/` app works on this Mac only**: `bundle-macos.sh` copies no resource
  bundle for the RevenueCat SDK. Use the Xcode archive for anything that leaves
  this Mac.
- A `Date` saved as seconds and read back is not bit-for-bit equal unless it is
  a whole second. Compare with a tolerance.

**Web**

- **Never run `npm run build` while `next dev` is serving**: they share `.next/`
  ("Cannot find module './NNN.js'"). Cure: stop dev, `rm -rf apps/web/.next`,
  restart.
- **`public/sw.js` is a kill switch. Do not delete it as unused**: it removes a
  service worker left by the site that used this domain before. Nothing here
  may register one.
- TypeScript stays at 5.9 (`next build` crashes on 7) and ESLint at 9.
- Hydration warnings about `data-*` attributes on `<html>` or `<body>` come from
  browser extensions, not from us.
