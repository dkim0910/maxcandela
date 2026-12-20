# CLAUDE.md — MaxCandela

Guidance for Claude Code (and humans) working in this repository.

## Working agreements

- **Do not commit.** The maintainer commits personally; Claude prepares changes
  and verifies builds/tests, then stops. (Standing instruction from 2026-07-18.)

## What this project is

MaxCandela raises a Mac display's usable brightness beyond the SDR ceiling by
lighting up the display's **Extended Dynamic Range (EDR)** headroom. Think
Vivid / BetterDisplay's brightness-boost feature, built from scratch. macOS
only — the target hardware is MacBook Pros with XDR panels. No Android/Windows.
Since 2026-11-21 the app is a **menu-bar toolbox** and the boost is one of its
29 tools (15 free, 14 Pro — see "The toolbox pivot").

It's a monorepo with two apps:

- **`apps/macos/`** — native menu-bar app, Swift + AppKit + Metal. Build system
  is **Swift Package Manager** (no checked-in `.xcodeproj` — SwiftPM drives dev
  builds and tests; XcodeGen generates the project for the App Store build).
  On a new install a single click on the ☀️ status icon opens the menu (boost,
  Extra Dim, Warmth, the tools, purchases, Options, Legal ▸ Get Support, Quit).
  Installs from before the toolbox keep the original gesture — single click
  toggles full brightness, double-click or right-click opens the menu — and
  Options ▸ "Clicking the Icon Toggles the Boost" switches either way
  (`resolveClickBehaviour`). In toggle mode, on a display with no EDR headroom
  a single click opens the menu instead —
  App Review rejected a build where the menu was right-click-only and the
  reviewer's MacBook Air hit a dead end (2026-07-20; see
  `docs/app-review-reply.md`). There is
  deliberately **no boost slider** (removed 2026-07 — toggle always targets the
  panel's max headroom; a manual level didn't add value and confused testing).
- **`apps/web/`** — Next.js 16 (App Router, TypeScript, static export) site
  with a live boost demo (the toggle sits in the home page's `#demo` row; the
  nav bar only links to it). Unlocks brightness inside the browser via the
  HDR-video trick (see below).

Shared tooling lives in `scripts/`.

## Business model / App Store

Free download on the Mac App Store, 14-day full trial (5 days until 2026-11-22),
then in-app purchase:

- `com.maxcandela.pro.lifetime` — non-consumable, **$9.99**
- `com.maxcandela.pro.monthly` — auto-renewable subscription, **$0.99/month**

Purchases are per-Apple-ID (App Store rule — per-device licensing is not
possible on MAS; marketed as "one purchase, all your Macs"). `StoreManager`
implements StoreKit 2 entitlement checks + purchases; the trial clock uses the
App Store receipt's original purchase date (`AppTransaction.shared`,
tamper-proof) and falls back to the UserDefaults first-launch date when no
receipt is present (dev builds). The paywall gates *turning the boost on*,
Warmth and the Pro tools (`ProGate`); the free tools and Extra Dim are never
gated, and neither is turning the boost OFF or quitting (kill-switch
invariant). On a display with no EDR headroom, choosing "Turn Boost On" (menu
row or shortcut) shows a "no boost available" explanation instead of a fake
on-state; a click on the icon there always opens the menu.

DEBUG builds bypass the paywall so `swift run` stays usable; set
`MAXCANDELA_FORCE_PAYWALL=1` to test paywall flows in debug.

Packaging: `scripts/bundle-macos.sh` builds a universal release binary,
generates the icon (`scripts/make-icon.swift`), assembles `dist/MaxCandela.app`
with `Resources/Info.plist` (LSUIElement) + sandbox entitlements, codesigns
(ad-hoc by default; `SIGN_IDENTITY`/`INSTALLER_IDENTITY` + `--pkg` for App
Store upload). App Store Connect steps are listed at the top of that script.

## Core technical concept — read this before touching brightness code

macOS enforces a brightness cap on **SDR** (standard dynamic range) content —
typically ~500–600 nits — but keeps additional backlight headroom in reserve for
**HDR** content. Apple exposes that headroom to apps via EDR.

Key API surface:

- `NSScreen.maximumExtendedDynamicRangeColorComponentValue` — the *current* EDR
  headroom as a multiple of SDR white (1.0). E.g. 2.0 means the panel can render
  "white" twice as bright as SDR white right now. **This value is dynamic** — it
  changes with ambient light, battery state, thermal state, and current
  brightness. Poll/observe it; never cache it.
- `NSScreen.maximumPotentialExtendedDynamicRangeColorComponentValue` — the
  theoretical max headroom regardless of current conditions. Use for UI ("this
  display supports up to N×"), not for clamping live output.
- `CAMetalLayer.wantsExtendedDynamicRangeContent = true` — opts a layer into EDR.
- `CAMetalLayer.pixelFormat = .rgba16Float` — EDR requires a float pixel format.
- `CAMetalLayer.colorspace = CGColorSpace(name: .extendedLinearDisplayP3)` (or
  `.extendedLinearSRGB` / `.extendedLinearITUR_2020`) — an *extended* linear
  colorspace lets component values exceed 1.0.
- Rendering values `> 1.0` into that layer drives the backlight above the SDR
  cap. Value `1.0` == SDR white; `headroom` == the brightest the panel will go
  right now.

### The boost mechanism (implemented: trigger + gamma lift)

The effect we want is "make everything on screen brighter," not "put a bright
white rectangle on screen." Key OS behavior (verified on hardware via the web
app, 2026-07): **macOS compensates SDR pixels downward while EDR content is
displayed** — EDR presence alone raises the backlight but nothing visibly
brightens. So the implemented approach is two-part (the Lunar/Vivid "XDR
brightness" technique):

1. **EDR trigger** — a tiny (~4×4 px) click-through window in the corner of
   each boosted screen (`EDROverlayWindow`) rendering EDR white at the current
   headroom, which keeps the compositor in EDR mode with headroom engaged.
2. **Gamma lift** — `GammaController` scales every SDR pixel up into that
   headroom via display transfer tables (`CGSetDisplayTransferByTable`, formula
   fallback). **Hardware-verified 2026-07: macOS honors table values > 1.0**
   (screen visibly brightened). Two rules keep colors intact, both learned the
   hard way on hardware:
   - Tables hold *gamma-encoded* values: a luminance multiply of S needs an
     encoded gain of S^(1/2.2). Multiplying encoded values by S directly
     over-drives luminance by S^2.2 → channel clipping → washed-out color.
   - Never replace the calibration: read the display's current ColorSync
     tables once (cache before first lift; re-reading after would compound)
     and scale those, preserving per-channel curve shapes.

Safety facts: CG gamma changes are **per-process and auto-restore on process
exit** (crash-safe), and `CGDisplayRestoreColorSyncSettings()` is the explicit
restore used on disable/quit.

**Escalation path if both gamma experiments clamp at 1.0 on hardware:**
capture-and-remap — use `ScreenCaptureKit` to sample the framebuffer, re-render
it multiplied into EDR range, and present that. Accurate, but heavy: needs
Screen Recording permission, more GPU, and careful latency handling. Not built;
gated on the gamma finding.

Private-API fallback (evaluate only if EDR proves insufficient on some panels):
`DisplayServices` / `CoreDisplay` (`DisplayServicesSetBrightness`,
`CoreDisplay_Display_SetUserBrightness`). These control *native* brightness, not
above-cap boost, and are private — prefer the public EDR path. Do not ship
private APIs without a clearly documented reason here.

### Thermal handling (no fan control — it's impossible here)

The boost is a heat source. The app **cannot control fans**: SMC access needs
root or a privileged kernel helper, which the App Store sandbox forbids (apps
like Macs Fan Control ship outside the App Store for this reason). Shedding our
own heat is the only lever, and `ThermalMonitor` decides how much to shed.

**Why it is not `ProcessInfo.thermalState` (measured 2026-07-27).** That
property tracks *SoC* pressure and the boost's heat lands in the panel. On an
M1 Pro 16": `pmset -g therm` → "No thermal warning level has been recorded",
seven days of `thermalmonitord` logs → zero level transitions, live state
`.nominal` throughout a verified 4.0× boost. The original ladder hung off it
alone was **unreachable in the exact scenario it existed for**. Two more dead
ends, both measured, so don't re-litigate them: there is no panel thermometer
in the sandbox (`AppleCLCD2` has only a boot-time `InitialPanelTemperature`,
`PDCGlobalTemp` = 0), and live EDR headroom does *not* decay with panel heat
(pinned at 4.000 for 28 min).

So heat is judged on three axes, **lowest ceiling wins**:

- **`exposure`** (0…1) — the panel-heat estimate, and the only axis that
  responds to the heat the boost itself makes. It *relaxes* toward how hard the
  backlight is currently driven (`advanceExposure`, Newton's law, exponential
  so any tick length is exact). The response is **proportional**:
  `exposureCeiling` slides the ceiling from full at `easeAboveExposure` (0.5) to
  zero at `protectAboveExposure` (0.85).
- **`ChassisTemperature`** — battery sensor via IORegistry (public API, verified
  readable under the shipping entitlements). Real degrees, but **blind to
  display-only heat**: 20 min at 4.0× moved it 30.23 → 30.22 °C. It is there to
  catch a genuinely hot *machine*, not a hot screen. Hysteresis via
  `recoveryMarginC`; `nil` on desktop Macs silences this axis only.
- **`ProcessInfo.thermalState`** — kept for the case where something *else* is
  cooking the SoC while we add to it.

**The ceiling must be proportional, not stepped — do not "simplify" this back.**
A stepped ceiling over a linear heat integrator was built first and **pulsed on
hardware**: cut out → cool → return at half → climb → cut out, every ~25 min at
shipping constants. At the eased level the panel still accumulates heat, so any
fixed step re-reaches the cut-out threshold forever. Sliding the ceiling makes
driving harder always cost headroom, so the loop settles wherever supply meets
demand. Verified on hardware at an accelerated time constant: full 4.00× held,
then ceiling 1.00 → 0.95 → … → 0.67, settling at gamma gain **1.6196** (model
predicted 1.620) and dead steady for 3 min, with **zero** cut-outs.
`testClosedLoopSettlesInsteadOfPulsing` is the regression guard.

- `Limits{boostCeiling, dimTo, engagesEDR}`. `boostCeiling` scales only the
  boost above native. **`engagesEDR: false` is what actually sheds heat** — the
  trigger windows come down so the panel leaves HDR mode. A gamma dim alone
  leaves the compositor in EDR with the backlight budget open, so the screen
  only *looks* dimmer while it keeps heating. (That was a real bug: the ceiling
  reached the gamma lift but never the trigger.) Ordering matters — the gamma
  fade must land **before** the triggers drop, or headroom collapses under
  lifted pixels and clips them to white.
- `dimTo` caps *below* native and is set **only** by the OS's own `.critical`;
  our own heat ladder stops at "boost off". `targetScale(requested:
  currentHeadroom:thermalCeiling:dimTo:)` folds it in and the 30 Hz animator
  fades it.
- `thermalStateDidChangeNotification` triggers immediate re-eval. It is posted
  **on the global dispatch queue** (NSProcessInfo.h), so the callback hops to
  main — the controller touches NSScreen and main-thread-only state.
- Menu via `thermalStatus` (.normal/.eased/.paused/.dimmed).
- Tuning dials live together under "Panel-exposure model" in `ThermalMonitor`.
- DEBUG: `MAXCANDELA_FORCE_THERMAL=serious|critical|fair|nominal`,
  `MAXCANDELA_FORCE_TEMP=43.5` force each axis. For the exposure axis, shrink
  `thermalTimeConstantMinutes` temporarily — that is how the runs above were
  done.

**Future direction (not built):** a *non-sandboxed direct-download* build could
add real fan control via a privileged helper (`SMAppService`/`SMJobBless`, runs
as root, Developer ID + notarized, no SIP change with the clean API). That's a
separate product from the App Store build — different distribution, and it must
never drive fans *below* what macOS requests.

### Non-negotiable safety rules

- **Always clamp the live boost to the current `maximum…ColorComponentValue`.**
  Never render above the OS-reported *current* headroom — that's the OS's
  thermal/power ceiling. Re-clamp whenever the value changes.
- Provide an instant kill path: disabling the app must tear down overlays and
  restore native brightness immediately. We change no persistent system state,
  so "quit == back to normal" must always hold.
- Never bypass thermal throttling. If the OS lowers headroom, follow it down.

## Web app technique (apps/web)

**Critical fact (verified on hardware 2026-07): when HDR content is on screen,
macOS raises the backlight but simultaneously compensates SDR pixels downward,
so SDR content keeps the same apparent brightness.** A hidden HDR video
therefore does *nothing visible* — we tried it first and it failed. Any boost
strategy must lift the target pixels themselves into EDR range, not just wake
the backlight.

The working approach: a **fullscreen EDR-white video** covering the viewport
with `mix-blend-mode: multiply` and `pointer-events: none`. Multiply gives
`page × EDR-white(>1.0)` — the page's own pixels are scaled into HDR headroom
and genuinely brighten. Scope: only the browser window; a web page cannot
brighten other apps (that's the native app's job).

Rules that make this work:

- **Priming for an instant toggle**: on any EDR-capable display the clip plays
  *continuously* at 2×2 px in a corner (never `display:none` while priming — a
  hidden video drops out of the HDR pipeline). macOS's 1–2 s headroom ramp
  happens once at page load (invisible thanks to SDR compensation); the boost
  toggle is then a pure style swap (tiny corner ↔ fullscreen multiply), so
  brightness changes instantly. Trade-off: EDR mode stays engaged while the
  site is open.
- **Site-wide boost**: state + the video element live in
  `components/BoostProvider.tsx`, mounted in the root layout. All internal
  navigation MUST use `next/link` — a plain `<a>` triggers a full page load,
  unmounting the video and visibly blinking the boost off/on. sessionStorage
  (`maxcandela.boost`) restores the boost after hard reloads (muted video may
  resume without a gesture).
- **No glows in the CSS**: no `box-shadow` halos or `radial-gradient` washes —
  under the boost they multiply into EDR and read as light bleed ("blooming").
  Hard-edged gradients inside elements are fine.
- Two encodings are needed: **HEVC 10-bit PQ** (`hvc1`, BT.2020/SMPTE-2084)
  for Safari/Chrome-with-HEVC and **VP9 10-bit HLG** (BT.2020/arib-std-b67) as
  fallback. Both live in `apps/web/public/hdr/` and are committed; pick via
  `canPlayType`. **The shipping code uses `white-pq-1600.mp4` and
  `white-hlg.webm`** (`BrightnessUnlocker.tsx`) — verify against the source
  before believing any nit figure written down here.
- Regenerate them with `scripts/generate-hdr-video.sh` (needs ffmpeg). Gotcha:
  libvpx only writes the WebM Colour element if the *input frames* carry the
  metadata — hence the `setparams` filter in the script. Verify with
  `ffprobe -show_entries stream=color_transfer` after any change.
- Capability detection is `matchMedia('(dynamic-range: high)')` — a capability
  hint only, not a live headroom value.
- In the `BrightnessUnlocker` effect, never let error state or callbacks into
  the dependency array — a failed `play()` re-triggering the effect creates an
  infinite retry loop; a staleness flag silences the expected
  "play() interrupted by pause()" on fast toggles.

Structure: `components/BoostProvider.tsx` (root-layout context: state,
detection, sessionStorage, renders the video) → `components/
BrightnessUnlocker.tsx` (the video element + prime/boost styling).
`app/page.tsx` is the marketing page (hero, `#tools`, `#widgets` since
2026-12-20, `#pro`, `#display` with
the before/after and the `#demo` toggle row, pricing, FAQ);
`components/NavBar.tsx` is links-only (toggle
deliberately lives in the demo row); `components/LegalShell.tsx` +
`SiteFooter.tsx` wrap the secondary pages `/about`, `/privacy`, `/terms`,
`/support`, `/how-it-works`, `/betterdisplay-alternative`, `/vivid-alternative`, `/brightintosh-alternative`,
the guides `/xdr-brightness-measurements`, `/macbook-pro-screen-dim`,
`/make-mac-screen-darker`, `/keep-mac-awake` (2026-12-14) and the 404.
Guides take `articleSchema()` and the comparison pages `comparisonSchema()`
from `lib/schema.ts`, plus `updatedLabel()` for LegalShell's "Last updated"
— all dated from git, like the sitemap. `next.config.mjs` sets `output: 'export'` + `trailingSlash: true`
(folder/index.html per route so static hosts serve them).

### SEO / metadata / analytics (apps/web)

- **Domain**: `maxcandela.com`, single source of truth in `lib/site.ts`
  (`SITE_URL`). `layout.tsx` sets `metadataBase`, canonical, and OpenGraph/
  Twitter tags; the share image is `public/og.png` (1200×630, solid bg —
  generated by `scripts/make-hero.swift`). `app/sitemap.ts` and `app/robots.ts`
  emit `sitemap.xml` / `robots.txt` at build (both `force-static` for export);
  add new routes to the sitemap array. `SITE_URL` must NOT be exported from
  `layout.tsx` — Next rejects non-standard layout exports; hence `lib/site.ts`.
- **Brand mark**: `app/icon.png` (favicon), `app/apple-icon.png` (touch icon),
  `public/brand.png` (nav + footer), all from `scripts/make-icon.swift`.
  Favicon + nav mark are transparent; the touch icon is opaque on purpose —
  iOS composites alpha to black on the home screen.
- **Analytics**: GA4 — **LIVE** with real ID `G-2E5J2Q7FC8` (the `G-XXXX`
  placeholder era is over; `gaConfigured` in `lib/analytics.ts` now passes).
  Web = `lib/analytics.ts` (`GA_ID`) + `components/Analytics.tsx` (gtag,
  IP-anonymized, ad signals off); events fire via `trackEvent`. App =
  `Analytics.swift` (Measurement Protocol, anonymous per-install UUID, nothing
  in DEBUG). Analytics changed the privacy posture — keep `/privacy` and the
  App Store privacy label ("Usage Data → Analytics, not linked to identity")
  in sync.
- **Cookie consent (2026-12-13)** — Consent Mode v2 in `lib/consent.ts`. An
  inline bootstrap, first in `<body>`, sets all four signals denied for the
  EEA, UK and CH (by IP, gtag's `region`) and granted elsewhere, then applies
  the saved choice (`localStorage` `maxcandela.consent`). It is the **only
  loader of AdSense**: on Accept, or with no choice and no bar — and only
  while `ADSENSE_ENABLED` (same file) is true. **It is false since
  2026-12-14**: AdSense rejected the site, so the loader was ~200 KB and a
  cookie for no ads. `/privacy` says the site is registered but loads no ad
  code; flip the flag and that sentence together once AdSense approves. Do not put the
  AdSense `<script>` back in the layout — ownership is proven by the
  `google-adsense-account` meta tag instead. `components/ConsentBar.tsx` shows
  on European time zones and from the footer's "Cookie settings"; Accept and
  Reject have equal weight on purpose. gtag still loads for everyone
  (advanced mode: cookieless pings when denied). Serving AdSense ads in the
  EEA/UK still needs a Google-certified CMP (AdSense → Privacy & messaging) —
  console-side. Seen in headless Chrome at desktop width with a Berlin time
  zone; the phone layout was checked in CSS only (headless Chrome will not go
  under ~500 px).
- **Conversion tracking (RevenueCat)** — `ConversionTracker.swift`, added
  2026-09-03 to answer "how many trials end up buying". Wired in
  *purchases-completed-by-my-app* mode (`.myApp` + `.storeKit2`):
  `StoreManager` keeps doing every StoreKit call and `currentState()` remains
  the licence's source of truth; RevenueCat only gets told. Three touch
  points: `configure()` in `applicationDidFinishLaunching` (the install becomes
  a customer, "first seen" that day → **New Customers** chart),
  `record(_:)` inside `StoreManager.purchase` after verification and before
  `finish()` (purchases via `Product.purchase()` never reach
  `Transaction.updates` in-process, so without this call RevenueCat would see
  only renewals → **Conversion to Paying** / **New Paying Customers**), and
  `update(licenseState:)` from `refreshLicense()` (subscriber attributes
  `license_state` = trial/expired/licensed + `trial_days_left`, for customer
  lists). **That call must be followed by
  `syncAttributesAndOfferingsIfNeeded()`** — the SDK otherwise uploads
  attributes only when the app resigns active or at the next launch, and an
  accessory app never resigns active. Found live on 2026-09-03: the customer
  appeared in the dashboard with no `license_state`; with the explicit sync
  the values landed within seconds (verified `trial` / `3` from a
  `FORCE_TRIAL=3` run). `syncPurchases()` runs after Restore Purchases. App user ID is
  `Analytics.clientID` — the GA UUID — so there is still exactly one anonymous
  identifier. **Our app-side trial does not appear on RevenueCat's "Trials"
  chart**: that chart counts App Store introductory free trials on
  subscriptions, which we don't offer; the app-side clock is invisible to the
  store. Filter on `license_state` instead. Key handling mirrors GA: public
  SDK key (`appl_…`, designed to ship in the binary) in Info.plist
  `RCPublicAPIKey` — committed with the real key since the console side was
  set up (it was committed empty before that), and overwritten from
  `RC_PUBLIC_API_KEY` in `.env` when that is set, by both `bundle-macos.sh`
  and the Xcode post-build script; empty ⇒ silently off. DEBUG reads `MAXCANDELA_RC_API_KEY` from the environment or stays off.
  SDK is `purchases-ios-spm` (SPM-only mirror), `from: 5.109.0` in *both*
  `Package.swift` and `project.yml` — keep them equal, and never below
  5.100.0 (see the 7934 item in the TODO list). `Package.resolved` is
  gitignored, so a fresh clone may resolve a newer 5.x. **Since 5.109.0 the
  SDK ships resources** (`RevenueCat_RevenueCat.bundle`: privacy manifest +
  `checkpoints`, read via `Bundle.module` in `CheckpointRuleDeliveryStore`).
  Xcode embeds the bundle in the archive, so the App Store build is fine;
  `scripts/bundle-macos.sh` copies no resource bundle, and SwiftPM's
  accessor then falls back to this Mac's absolute `.build` path — so a
  `dist/` app works on the build machine only and would `fatalError` on
  another Mac if that code path ran. Use the Xcode archive for anything
  that leaves this Mac. The
  SDK's own `Transaction.updates` listener runs alongside ours and never
  finishes transactions in this mode (`finishTransactions` is false when
  purchases are completed by the app — read in the 5.87.1 source, not the
  docs). Verified 2026-09-03 on the bare debug binary with a fake key: the
  SDK configures without a bundle and fails cleanly with "Invalid API Key".
  `/privacy` discloses RevenueCat; the App Store privacy label must add
  Purchases + User ID (see Outstanding).

## Native app architecture (apps/macos)

```
main.swift            → NSApplication bootstrap, .accessory activation policy
AppDelegate           → lifecycle; owns MenuBarController + BrightnessController
AppMenu               → the invisible main menu. An accessory app shows no menu
                         bar, but ⌘X/⌘C/⌘V are dispatched via
                         mainMenu.performKeyEquivalent BEFORE the responder
                         chain — with no Edit menu, paste is dead in every text
                         field we present. Do not delete it as "unused UI".
MenuBarController      → NSStatusItem. New installs: single click = menu.
                         Installs from before the toolbox, or with Options ▸
                         "Clicking the Icon Toggles the Boost" on: single
                         click = instant toggle; double
                         click / right-click = menu; single click on a
                         no-headroom display = menu (so Quit stays reachable
                         where the boost can't work — the App Review path).
                         Menu: "Turn Boost On/Off" carrying the live figure on
                         the same row (attributedTitle, dimmed suffix), stated
                         as headroom *left* — 0.00× once driven to the ceiling.
                         Figures are **per display** (one row each when several
                         can boost); never collapse them, headroom is a ratio
                         against that panel's own SDR white. A second line
                         appears *only* to explain something — thermal
                         ease/pause/dim, or the no-headroom copy.
                         Then the Extra Dim and Warmth sliders, Warmth
                         Schedule ▸, the Tools section (flat or grouped —
                         MenuGroups), and under "MaxCandela Pro" the licence
                         line and the two buy items (top level — they must not be
                         missable), Purchases ▸ (Restore Purchases, Redeem
                         Code…, View in Mac App Store), Options ▸, Legal ▸ (Terms,
                         Privacy, Get Support), Quit. No boost slider. Restore
                         Purchases stays visible in every license state
                         (Guideline 3.1.1) — but "Redeem Code…" hides once
                         `StoreManager.ownsLifetime`, i.e. the permanent unlock
                         is owned. Keyed on that, NOT on `.licensed`: a monthly
                         subscriber is licensed too, and subscription offer
                         codes are exactly what they might still redeem.
                         Owns licence *enforcement*:
                         enforceLicense() restores or suspends the boost once
                         currentState() resolves — see the trial-enforcement
                         note in the status list.
SupportMessages        → user-facing "which Macs are supported" copy, kept
                         out of the UI layer so it's unit-testable
BrightnessController   → orchestrator: tiny EDR trigger per boost-capable
                         screen; 0.25 s headroom poll (`pollInterval` — sized
                         for how fast the boost must follow the brightness
                         slider, not for the heat model, which integrates over
                         real elapsed time and so is tick-length agnostic);
                         gamma lift fades via 30 Hz animator; toggle-on targets
                         max headroom
ThermalMonitor         → the heat guard: panel-exposure model + chassis
                         temperature + OS thermal state → Limits{boostCeiling,
                         dimTo, engagesEDR}. See "Thermal handling".
ChassisTemperature     → battery-sensor °C via IORegistry (public API,
                         sandbox-safe); nil on Macs with no battery
GammaController        → per-display SDR→EDR lift via transfer tables
                         (table w/ >1.0 values, formula fallback); restoreAll()
DisplayManager         → enumerates NSScreens, reports EDR capability per screen,
                         observes NSApplication.didChangeScreenParametersNotification
EDROverlayWindow       → ~4×4 px borderless click-through corner window per
                         screen; hosts the CAMetalLayer EDR trigger patch
MetalRenderer          → owns MTLDevice/queue; drives the CAMetalLayer render
                         loop (CADisplayLink via NSView.displayLink, capped
                         at 30 Hz on purpose — see Gotchas); clears
                         drawable to EDR white ×boost
Preferences            → UserDefaults-backed enabled flag + boost level, Extra
                         Dim, Warmth and its schedule, the shortcut, excluded
                         displays, the Boost Only In apps, and the Options
                         switches (pause on battery, shortcut on, click
                         behaviour, menu layout)
PowerMonitor           → on-battery? + change callback (public IOKit.ps)
ShortcutRecorderView   → the key-capture box in Change Shortcut…
WarmthSchedule         → "Only at Night" factor with 30-min ramps (pure)
ReviewPrompt           → App Store rating ask, gated hard: a boost route and
                         (2026-12-13) a tool-use route (see TODO list)
GlobalHotKey           → opt-in shortcut (default ⌃⌥⌘B) via Carbon RegisterEventHotKey; routes
                         through MenuBarController.toggleBoost so the licence
                         gate and "off is never gated" apply to it too
LoginItem              → Launch at Login via SMAppService.mainApp; the system
                         is the source of truth, never a cached flag
SliderMenuItemView     → labelled NSSlider hosted in an NSMenuItem.view
KnownIssues            → M5 Pro / M5 Max check for the one-time notice (below)
Tools/                 → the toolbox: MenuTool (contract), KeepAwakeTool,
                         TimerTool, FocusTool, BreaksTool, ClipboardTool +
                         ClipboardPanel + TextTransforms, ScratchpadTool,
                         ColorPickerTool, GeneratorTool (+ QRCode),
                         WorldClockTool, MonthCalendarTool, AudioTool,
                         SystemTool, AIUsageTool (+ AIUsage, AIUsageClient,
                         GoogleUsage, KeychainStore, ClaudeCodeUsage,
                         ClaudePlanLimits), DesktopTool; Pro (ProGate):
                         MenuBarHiderTool, WindowSnapTool (hidden when
                         sandboxed), ScreenshotTool, ScreenTextTool (twice:
                         text and codes), ShortcutsTool, CalendarTool,
                         BluetoothTool, FileShelfTool, WindowDimmerTool,
                         ExtraDockTool (+ ExtraDockModel, ExtraDockPanel),
                         AppVolumeTool. The list that counts is
                         `MenuBarController.tools`. See "The toolbox pivot"
                         and "Ten more tools"; AI Usage has its own section.
MenuGroups             → MenuGroup (the five categories) + MenuLayout (flat,
                         the default, or grouped) for the Tools section
MenuStyling            → NSMenuItem.symbol(_:) / NSMenu.addSection(_:) helpers
MenuSearch             → "Search Tools…": walks the live status menu into
                         runnable rows ("Clipboard ▸ UPPERCASE") and ranks
                         them (pure, MenuSearchTests). Never calls
                         NSMenu.update() — that fires menuNeedsUpdate, which
                         starts a Bluetooth scan and loads calendar events.
                         An empty query lists rows ≤ 2 levels deep only.
MenuSearchPanel        → the search window; runs the chosen row with
                         performActionForItem after it closes, so locked Pro
                         rows open the paywall exactly as in the menu
StoreManager           → StoreKit 2: product IDs, 14-day trial clock,
                         currentState() (the licence's source of truth),
                         purchase, restore, Transaction.updates listener
Analytics              → anonymous GA4 via the Measurement Protocol; off in DEBUG
WelcomeViewController  → the first-run popover anchored to the ☀️
WidgetHelp             → how to add the widgets: the "Add Desktop Widgets…"
                         row under Search Tools (its dialog), and one
                         sentence in the welcome. Only in a build that has
                         the extension. Not in build 31 — see the TODO list.
BoostAutomation       → Shortcuts actions + maxcandela://boost/on|off|toggle
                         route through MenuBarController.setBoostFromAutomation:
                         the click's rules, no dialogs. BoostIntents holds the
                         App Intents (metadata only in the Xcode build).
ConversionTracker     → RevenueCat in "purchases completed by my app" mode:
                         registers the install at launch, records StoreKit 2
                         purchases after StoreManager verifies them, mirrors
                         the licence state as subscriber attributes. A ledger
                         for the trial→paid charts, never on the entitlement
                         path. See "Conversion tracking (RevenueCat)".
WidgetFeed             → the app's side of its desktop widgets: saves what
                         they show into the app group's container and asks
                         WidgetKit for a reload when it changed. Inert in any
                         build without the extension (`swift run`, `dist/`).
WidgetSwitchBoard      → the app's side of every press on a widget (a
                         distributed notification): a Switches tile, a
                         Timer & Focus button, AI Usage's refresh. Does it,
                         answers in switches.json, and keeps that file in
                         step with the switches whoever threw them.
                         MenuBarController.installWidgetSwitches() wires
                         all of it up.
WidgetShared/          → compiled into the app AND the widget extension:
                         WidgetShare (group, file names, links), WidgetModels
                         (what each widget is handed + its pure logic).
                         Foundation only. Tools/SystemStats is shared the
                         same way; Tools/AIUsageWidgetFeed turns a report
                         into what the AI Usage widget shows.
WidgetExtension/       → (outside Sources/, Xcode-only target
                         MaxCandelaWidgets) the four WidgetKit widgets. See
                         "Widgets".
```

Data flow: toggle → `BrightnessController` → per-tick
`targetScale(requested, currentHeadroom)` → trigger renderer boost + gamma
lift (faded by the animator) per display.

Also removed 2026-07: the web app's three-level boost selector. Codec
detection remains and picks **`white-pq-1600.mp4`** (HEVC) or
**`white-hlg.webm`** (fallback). *(Corrected 2026-08-27: this said the
1000-nit clip was the one in use — it is not, and has not been. The unused
`white-pq-700.mp4` and `white-pq-1000.mp4` were deleted 2026-10-01;
`scripts/generate-hdr-video.sh` regenerates them if ever needed.)*

## Build / run / test

```bash
# macOS app (from apps/macos/)
swift build                 # debug
swift run MaxCandela        # launch the menu-bar app  (pkill -x MaxCandela first
                            #   — a second instance means two ☀️ in the menu bar)
swift build -c release      # release
xcodegen generate && open MaxCandela.xcodeproj
                            # open in Xcode (Archive / App Store upload live there —
                            #   the .xcodeproj is gitignored, so generate it first)
swift test                  # unit tests — 420 across 24 suites (one per file in
                            #   Tests/MaxCandelaTests/). Pure logic only: no test can
                            #   observe the backlight, see "Verifying a
                            #   brightness change actually works".

# Web app (from apps/web/)
npm install
npm run dev                 # http://localhost:3000
npm run lint                # `eslint .` — flat config in eslint.config.mjs (ESLint 9)
npx tsc --noEmit            # safe to run while dev is serving — prefer this
npm run build               # static export → apps/web/out/  (NOT while dev runs)
```

```bash
# App Store upload (from apps/macos/) — bump MARKETING_VERSION +
# CURRENT_PROJECT_VERSION in project.yml AND CFBundleShortVersionString +
# CFBundleVersion in Resources/Info.plist first (they must match; Apple wants
# a new version string once the previous one has shipped, not just a new build).
# In App Store Connect name the version "V<version>+<build>" ("V2.1.9+29") —
# Daniel's naming, on purpose; the store shows it verbatim.
# The version moves WITH the build: 2.1.9 is 29, 2.1.10 is 30, 2.1.11 is 31.
# Never a new build under the old version (2026-12-18: a "2.1.9 (30)" was
# uploaded by mistake and had to be redone as 2.1.10 (30)).
xcodegen generate           # only if project.yml changed (the .xcodeproj is gitignored)
xcodebuild -project MaxCandela.xcodeproj -scheme MaxCandela -configuration Release \
  -destination 'generic/platform=macOS' -archivePath build/MaxCandela.xcarchive \
  -allowProvisioningUpdates archive
                            # universal, sandboxed, .env keys injected → build/MaxCandela.xcarchive
xcodebuild -exportArchive -archivePath build/MaxCandela.xcarchive \
  -exportOptionsPlist ExportOptions.plist -exportPath build/export \
  -allowProvisioningUpdates
                            # re-signs with Apple Distribution and UPLOADS to App Store
                            #   Connect (uses the Apple ID signed into Xcode). Then:
                            #   App Store Connect → new version → attach the build → submit.

# GUI alternative, same result (the archive from above shows up in Organizer):
open -a Xcode               # Window ▸ Organizer ▸ Archives ▸ Distribute App ▸ App Store Connect ▸ Upload
```

### Beyond the boost (2026-11-21) — built, NOT yet verified on the glass

Added in one pass: **Extra Dim**, **Warmth**, **Options ▸** (Pause Boost on
Battery, Shortcut ⌃⌥⌘B, Launch at Login) and a one-time M5 Pro / M5 Max
notice. Builds, 64 tests pass. Nothing below has had the perceptual check this
file requires — do that before shipping.

- **The "idle state".** Every display the boost is *not* driving sits at
  `idleScale` (Extra Dim, floored at `GammaController.minimumDim` 0.2 so the
  screen can never black out, capped at 1.0 so it can never lift) plus Warmth.
  `applyIdleState()` owns that; `teardownAllOverlays()` now ends in it. With
  both adjustments at neutral and the boost off it calls `restoreAll()` —
  byte-for-byte the old behaviour for anyone who never touches the sliders.
  `shutdown()` restores unconditionally, so "quit == back to normal" holds.
- **Warmth only ever lowers channels** (red ×1, green/blue down), so it cannot
  break the clamp-to-headroom rule. The end point (G ×0.72, B ×0.42) is a
  guess, not a measurement — tune `warmthGains` by eye.
- **Sliders write the table directly, not through the 30 Hz animator** — a
  drag is already a stream of small steps. The boost's own fades still carry
  the current warmth (`gamma.apply(scale:warmth:to:)`).
- **Licence.** `BrightnessController.licensed` is false until
  `MenuBarController.enforceLicense()` calls `setLicensed()`; expired →
  `suspendForLicense()` clears it and Warmth goes back to native (saved value
  kept); its slider is disabled when expired. Warmth is a **Pro feature**.
  Extra Dim was too until 2026-11-22, when it went free and stopped depending
  on `licensed` at all (see "BetterDisplay follow-ups").
- **Pause on battery acts on transitions only** (`wasPausingForBattery`). The
  IOKit notification fires on every charge-percentage tick; a level-triggered
  version re-paused a boost the user had switched on by hand while on battery.
  `pausedForBattery` leaves `prefs.isEnabled` alone, exactly like a licence
  suspension, and resume checks `licensed` so plugging in can't outlive a trial.
- **M5 Pro / M5 Max.** Apple Developer Forums thread 819331 (FB22273730, open
  at macOS 27.2.1): `CGSetDisplayTransferByTable` returns success, reads back
  correctly, and does nothing on screen. Reported, **not reproduced by us**
  (dev Mac is an M1 Pro). Undetectable in code, so `showM5NoticeIfNeeded()`
  asks once, after the first switch-on, whether the screen got brighter and
  tells the user not to buy if it didn't. `/support` carries the same answer.
  Extra Dim and Warmth use the same call and would be dead on the same Macs.
  Delete `KnownIssues` once Apple ships a fix.
- **Unverified, in order of risk:** (1) whether a cached base table goes stale
  under Night Shift / True Tone while an adjustment is held for hours — the
  boost has always had this exposure, but the adjustments are held far longer;
  (2) slider look and alignment inside the menu; (3) `RegisterEventHotKey` and
  `SMAppService.mainApp` inside the *sandboxed* build — `swift run` cannot
  test Launch at Login at all (not a bundle; `register()` throws);
  (4) Guideline 2.4.5(iii): Launch at Login must stay off by default.
- No new analytics events, so `/privacy` and the privacy label are unchanged.
  The App Store description does not mention any of this yet.
- DEBUG: `MAXCANDELA_FORCE_BATTERY=1|0`, `MAXCANDELA_FORCE_CHIP="Apple M5 Max"`.

Second pass, same day — also built, also **not verified on the glass**:

- **Rating prompt** (`ReviewPrompt`). Paying or trial customer (never
  expired — trial users were let in 2026-11-22, see below), ≥ 10
  boost switch-ons over ≥ 7 days, once per app version, never on a chip in
  `KnownIssues`, 3 s after the click. DEBUG logs instead of asking. Apple
  decides whether the system sheet actually appears; whether it shows at all
  for an `.accessory` app is untested. *(Widened 2026-12-13 with a tool-use
  route that reaches free users too — see the TODO list.)*
- **Warmth schedule** (`WarmthSchedule`): "Only at Night", whole hours, start
  16–23 and end 4–10 so no invalid window exists. Fixed hours on purpose —
  sunset/sunrise needs location (prompt + entitlement + privacy label). The
  edges ramp over 30 min via a 30 s timer; dragging the slider previews full
  warmth for 4 s so setting it at noon shows something.
- **Per-display boost.** `boostTargets(in:)` replaced `supportsBoost` wherever
  the controller decides what to *drive*; the per-display menu rows are now
  that display's switch. Keyed on `DisplayInfo.stableID` (a UUID —
  `displayID` changes per session). `effectiveExclusions` ignores a saved
  exclusion when only one boost-capable display is attached or all would be
  excluded: the rows only exist with several displays, so an undocked laptop
  would otherwise have a toggle that does nothing and no way to fix it.
  **Untested with a second HDR display** — none here.
- **Configurable shortcut.** `Shortcut` + `ShortcutRecorderView` (Options ▸
  Change Shortcut…). The recorder captures in `performKeyEquivalent`, because
  `AppMenu`'s Edit menu takes ⌘C/⌘V before `keyDown`. Our own hot key is
  unregistered while the dialog is open so pressing it doesn't toggle the boost.
- **Boost Only In** (Options ▸). `pausedForApp`, judged on
  `didActivateApplicationNotification`, ignoring our own activations (our
  alerts would otherwise drop the boost). Apps are picked from the running
  list — no NSOpenPanel, so no new entitlement. A manual switch-on in an
  unlisted app lasts until the next app switch. **Each switch in or out of a
  chosen app is a full EDR engage / teardown** (1–2 s headroom ramp up, hard
  restore down) — judge on hardware whether that is tolerable when alt-tabbing.
- `resumeIfStillWanted()` is now the single place the licence, battery and
  app holds are weighed before the saved boost comes back.

### The toolbox pivot (2026-11-21) — direction set by Daniel, first batch built

Daniel's call: MaxCandela becomes a **menu-bar toolbox**; the brightness boost
is one feature among many. What exists is the foundation and five tools. What
has **not** been decided or changed is listed at the end — do not assume it.

- **`Tools/MenuTool.swift`** is the contract: one top-level menu item per
  tool, `menuWillOpen()`, `tick()` (5 Hz while the menu is open),
  `statusText` (text beside the ☀️), `shutdown()`. Adding a tool = one file in
  `Sources/MaxCandela/Tools/` + one entry in `MenuBarController.tools`.
  Rules: public API only, no new entitlement, no persistent system state,
  pure logic split out and tested (`ToolsTests`).
- **Keep Awake** — `IOPMAssertion` (PreventUserIdleDisplaySleep), 30 min / 1 /
  2 / 4 h / until off. Released at quit; the OS drops it anyway if we die.
- **Timer** — presets, countdown shown beside the status icon
  (`refreshStatusText`, monospaced digits so the menu bar doesn't twitch),
  "Glass" sound at the end. No notification permission on purpose.
- **Clipboard** — twelve text tools (`TextTransform`: case, trim, sort/dedupe
  lines, URL, Base64, JSON) that rewrite the clipboard on click, returning nil
  → beep rather than blanking it on invalid input. **History is opt-in, memory
  only, capped at 15, and skips `org.nspasteboard.ConcealedType/TransientType`**
  (password managers). Opt-in because of macOS pasteboard privacy
  (`NSPasteboard.accessBehavior`, 15.4+): reports conflict on whether macOS 26
  enforces the "app read your clipboard" alert by default. **Untested here** —
  watch for a system prompt when history is switched on.
- **Color Picker** — `NSColorSampler` (system loupe, no Screen Recording
  permission), copies `#RRGGBB`, keeps 8 recents with swatches.
- **System** — CPU (`host_statistics`, delta between 1 s samples), memory
  (active + wired + compressed), disk free, battery % / health / cycles
  (`AppleSmartBattery`, the entry `ChassisTemperature` already reads), uptime,
  local IP (click to copy). **No fans, no temperatures beyond the battery
  sensor** — SMC needs the privileged helper the sandbox forbids.
- **Researched and ruled out for the App Store build:** volume boost (audio
  driver), keyboard backlight / system brightness / DDC (private API), dark-mode
  toggle and hide-desktop-icons the usual way (Apple Events / `defaults` +
  killing Finder), lock screen and display-sleep-now (private), scheduled
  power events (DTS: not supported in the sandbox), window snapping and
  auto-paste (Accessibility permission — allowed on the MAS, but a permission
  prompt and a different review conversation; not attempted).
- **Feasible next, not built:** hide-menu-bar-icons (the Hidden Bar technique),
  break reminders, a scratchpad, world clocks, mic mute (CoreAudio — sandbox
  behaviour unverified), Bluetooth device quick-connect (needs the bluetooth
  entitlement), a desktop "curtain".

**Full overhaul, same day (Daniel: "change everything … to get users and be
competitive", prompted by Apple's PROLED XDR MacBook Pro).** Decisions 1, 3
and the site headline below were therefore *taken* — as defaults Daniel can
reverse, not as things he spelled out:

- **Tools free, display tools Pro.** Seven tools (now including **Generate** —
  UUID / password via `SecRandomCopyBytes` with rejection sampling / Unix time
  / ISO date / lorem — and **World Clock**, 20 fixed cities, "tomorrow /
  yesterday" suffix) have no licence check. Pro = boost + Warmth (Extra Dim
  went free 2026-11-22).
  Paywall, licence line, welcome popover, site pricing (a third "Free" card)
  and `docs/app-store-listing.md` all say so. Reversing it means gating
  `MenuBarController.tools` and rewriting all of those.
- **A single click opens the menu for new installs**; existing installs keep
  click-to-toggle (`resolveClickBehaviour`, keyed on the welcome-seen flag,
  must run before the welcome sets it). Options ▸ "Clicking the Icon Toggles
  the Boost" flips it. The App Review dead-end (no-headroom Mac) is now
  impossible by default rather than by special case.
- **Site is toolbox-first**: `<h1>` "Ten Mac tools. One menu-bar icon.",
  title/OG/description rewritten, sections Tools → Display → before/after →
  demo → pricing → FAQ. This **gives up the home page's brightness-keyword
  headline on purpose**; `/how-it-works/` and the display section's `<h2>`s
  still carry that query. Watch Search Console after it ships.
- **PROLED XDR (tandem OLED, 1,000 nits sustained / 2,000 peak per Apple's
  paper) is untested** and the site says so, alongside the M5 Pro / M5 Max
  caveat. Do not write "2021 or later" as if it covered every newer model.
- *(Superseded.)* This pass was versioned 2.0.0; it went to review as
  2.0.0 (20) and was then withdrawn in favour of **2.1.4 (24)** — see the
  version list under "Current status / TODO". `docs/app-store-listing.md`
  now holds the 2.1.4 listing.
- 96 tests.

**Pro tools pack (same day; Daniel: users won't pay for ten small features).**
Pro now = display tools + six tools that each stand in for a paid app.
113 tests. **Everything in this block compiles and has tested pure logic, and
almost none of it has been run** — treat it as unverified until someone uses
it on a real Mac:

- **`ProGate`** (`Tools/ProGate.swift`) is the single licence question for
  tools. `MenuBarController.enforceLicense()` is the only writer;
  `requestUpgrade` shows the paywall. `MenuTool.isPro` tools get a "— Pro" row
  in their place when locked (`lockedItems`), and each stands down via
  `ProGate.observe` (shortcuts unregistered, hidden icons released).
- **`GlobalHotKey` now routes by id.** Carbon delivers every hot-key press to
  every handler on the application target, so there is one static handler and
  a registry; the old per-instance handler would have fired *all* shortcuts on
  any one press as soon as a second existed.
- **Hide Menu Bar Icons** — the Hidden Bar technique (divider status item
  whose length goes to 10,000). No permission. *Unseen:* whether macOS 26
  still pushes neighbours off-screen, and where the two items land.
- **Window Snapping** — Accessibility API, prompt on first snap, ⌃⌥ arrows /
  ↩ / C opt-in. *Not run:* the dev binary has no AX grant. Size→position→size
  ordering is the usual fix for clamped moves; unverified here.
- **Copy Text from Screen** — `RegionSelectionWindow` overlay →
  `SCScreenshotManager.captureImage` (CGWindowListCreateImage is gone from the
  macOS 15 SDK) → `VNRecognizeTextRequest`. Screen Recording permission.
  *Not run.* Multi-display and Retina `sourceRect` scaling are the likely
  bugs.
- **Clipboard manager** — `ClipboardHistory` grew pins, search and a capacity
  argument (15 free / 200 Pro; pins are never evicted); `ClipboardPanel` on
  ⌃⌥⌘V; "Remember After Quit" writes
  `Application Support/MaxCandela/clipboard-history.json` and turning it (or
  history) off deletes the file. It **copies, it does not paste** — pasting
  into the front app needs Accessibility. *Panel layout unseen.*
- **Shortcuts** — typed names, run via `shortcuts://run-shortcut?name=`. No
  public way to list a user's shortcuts from the sandbox.
- **Next Meeting** — EventKit. Added the
  `com.apple.security.personal-information.calendars` entitlement and
  `NSCalendarsFullAccessUsageDescription`. **Inert under `swift run`** by
  design: macOS kills a process that requests Calendar access without the
  usage key, and a bare binary has no Info.plist. Test in `dist/`.
- **Sound** (free) — CoreAudio HAL: default output/input, mic mute. Device
  listing is tested on the dev Mac; whether the sandbox allows the *writes* is
  not.
- Three more clipboard text tools: SHA-256, MD5, Decode JWT (signature not
  verified — it says so).
- Site, `/privacy`, and `docs/app-store-listing.md` describe all of this
  ("17 Mac tools", a Pro section, a permissions FAQ). **That copy is ahead of
  the evidence**: do not ship it for a tool that fails its hardware check —
  cut the card instead.
- App Review: three permission prompts and a new entitlement where there were
  none. Expect questions; the listing draft notes what to explain.

**Still not decided — Daniel's calls:**
1. **Name and icon.** Still "MaxCandela" and ☀️ — a name that means "maximum
   brightness" on a toolbox. Renaming costs the domain, the ranking and the
   store identity, so it was left alone.
2. ~~`og.png` and the store screenshots~~ — done: the store screenshots were
   redone 2026-11-22, and `og.png` shows the toolbox since 2026-12-13
   (`scripts/make-hero.swift` draws the home headline plus the real menu from
   `public/menu-main-2x.webp`; alt text is `OG_IMAGE_ALT` in `lib/site.ts`).
   Re-run it after `make-app-screenshots.sh` → `optimize-web-images.sh`
   whenever the menu changes, and keep its copy in step with the hero.
3. **Menu vs panel** — answered additively on 2026-12-13: the menu stays (it
   is the App Review path to Quit/Restore) and **Search Tools…** finds any row
   by typing (see "Ten more tools"). A full panel UI is still not built.

**Website follows the pivot (2026-11-21).** Home page gained a `#tools`
section (`TOOLS` in `app/page.tsx`, reusing the feature-card styles), a "what
else does it do" FAQ, and wording that scopes the XDR requirement to *the
boost*; nav has a Tools link; `/about`, `/privacy` (clipboard, colour picker,
system read-out are local-only) and `/support` updated. The hero, `<h1>` and
`<title>` are **still brightness-led on purpose** — that is the query the site
ranks for; a toolbox-first headline is a positioning call nobody has made.
The site states no price for the tools (free-vs-Pro is undecided) but the
pricing cards do list Extra Dim and Warmth, matching the code.
⚠️ **Do not push this to `main` before the app release that contains the
tools is live** — pushes touching `apps/web/**` auto-deploy, and the store
build (1.1.7) has none of these features.

**Site redesign (2026-11-21, after Daniel called the first pass "AI slop").**
Checked in a browser this time, desktop width only. What changed and why is
in the header comment of `app/globals.css`; the short version:

- No emoji, no card grids, no gradient headline, no pill eyebrow, nothing
  centred by default. Left-aligned, hairlines, one accent.
- The hero **is** a MacBook screen (`.hero`: bezel, notch, system menu bar
  across the top, fading out at the bottom). The headline sits on the
  desktop; `MenuShot` drops open from the ☀ in `MockMenuBar` at the right —
  both in `components/MenuMock.tsx`. The menu bar is drawn in HTML/CSS; the
  **menu is a real capture** (`public/menu-main-{1x,2x}.webp`, true size 278
  CSS px; since 2026-11-22 the next release's sandbox-gated flat menu, 1,018 pt since Extra Dock,
  cropped by the hero's fade via a −455 px bottom margin) since 2026-11-22. The HTML drawing it replaced had drifted (no
  icons, no Warmth Schedule, nothing below Pro Tools). After any change to
  `MenuBarController.buildMenu()`, re-run `scripts/make-app-screenshots.sh`
  then `scripts/optimize-web-images.sh` (which crops `raw/main.png` via
  `scripts/crop-menu-shot.swift`), and update the `<img>` width/height if the
  menu's size changed.
- *(Superseded 2026-11-26, after Daniel still called it AI slop.)* All 27
  tools are one line each in the same three-column `.tool-list` (free, then
  Pro, with the Pro permissions stated once under the list); no uppercase
  label over any heading; the display tools, the before/after and the demo
  are one `#display` section (the demo is a plain row, `#demo` kept for the
  nav and the links from `/how-it-works/` and `/betterdisplay-alternative/`);
  pricing is two cards, Free and Pro, with Monthly folded into Pro. Home
  page 8,528 → 6,193 px tall at 1728 px wide.
- Buttons no longer lift on hover and the primary is flat amber.
- **Pricing and the FAQ are centred** (Daniel, 2026-12-14: "the price and
  below is all to the left"): their 680–800 px columns hung off the left of
  the 1,120 px page. Headings and the fine print centre; text inside the
  cards and the FAQ stays left-aligned. Home page only; checked at 1728 and
  390 px. **Deployed 2026-12-14** (merge `e02fc21`; equal gaps measured on
  the live page).
- **Not checked:** phone widths (breakpoints exist at 600–900 px but nobody
  has looked), and the page under the live boost demo.
- **The before/after pictures were re-made 2026-12-20** (Daniel: "in our
  website the image is the old one"; they were from July, with the old
  welcome popover and his own Dock). `scripts/make-compare-shots.sh`
  captures the real menu with the boost off and on (two blank screens of
  ~6 s; not while another MaxCandela is boosting), and
  `make-compare-shots.swift` draws a desktop around it, so nothing personal
  is in the picture. The left half is the same picture at 55% of the light
  (550 against 1,000 nits): a screenshot can't record backlight, and both
  pages say so beside the slider. Then run `scripts/optimize-web-images.sh`.
  Re-run after a change to the menu, like the other captures.

**App Store screenshots (2026-11-21; new set 2026-11-22; seven since
2026-12-14; eight since 2026-12-20).** `scripts/make-app-screenshots.sh`
regenerates all eight into `assets/screenshots/store/` (2880×1800, opaque PNG):
toolbox, calendar, focus/breaks, clipboard, present (desktop/keep
awake/dimmer), generate/clocks, extra dock (its menu plus the dock itself,
raised to the menus' level), widgets. **The widgets shot is drawn, not
captured**: the script runs `scripts/smoke/render-widgets.sh`, whose
`showcase.png` (the six widgets, from the extension's own view code and
its sample figures, nothing behind them) becomes `raw/Widgets.png`; the
composer takes it as a `drawn` layer, which skips the backdrop check.
`WIDGET_SHOT_TIME` (ISO 8601) and `TZ` fix the moment and the zone, so the
World Clock does not tell where or when the picture was made. The showcase
uses the **medium** World Clock: the small one cuts "yesterday" to
"yester…" (a flaw in the widget itself, in build 31; not fixed). The same
`raw/Widgets.png` is the picture in the home page's `#widgets` section
(`optimize-web-images.sh` → `public/widgets-{1x,2x}.webp`, 704×524 CSS px;
`WIDGETS_WIDTH/HEIGHT` in `app/page.tsx`). **A version that waits for
review has its screenshots locked** (seen 2026-12-20: no file field, the
drop zone's button disabled; the text fields stay editable). To add
8-widgets.png, V2.1.11+31 was taken out of review, the screenshot uploaded
(8 of 10) and the version submitted again, the same day, on Daniel's word
("ok add it in apple", knowing it goes to the back of the queue). The full menu (1,018 pt since Extra Dock)
scrolls even on a 16″ MacBook Pro, so the composer fades it out below App
Volume (`mainFade`). Captures run with `APP_SANDBOX_CONTAINER_ID`
set so they show the App Store build's tool list (no Window Snapping), the
flat layout, and — for the calendar — an expired trial, so no real events can
appear. A markup-editor screenshot was tried twice and dropped (Daniel:
"looks bad"); don't re-add it unasked.
**No price words in a caption — "free" counts** (Guideline 2.3.7). 2.1.4 (24)
was rejected on 2026-11-25 for shot 1's "14 are free."; the caption was
reworded and `1-toolbox.png` recomposed the same day, the screenshot was
replaced in App Store Connect and 2.1.4 (24) resubmitted ("Waiting for
Review", 2026-11-25 6:26 PM). Prices and the trial belong in the description,
where 2.3.2 requires them. App Store Connect also holds a **2.1.4 (25)** that
this repo has no record of (source is at 24); it was deliberately not
submitted.
They are composed from **real captures** of the menus: the debug app's
screenshot mode (`MAXCANDELA_SHOT`, bottom of `MenuBarController.swift`)
covers the whole screen with an opaque backdrop, opens one real menu over it
and reports its rectangle; `screencapture -R` grabs only that, so no desktop
content can be in the picture, and the composer refuses any capture whose
corner is not the backdrop colour. Each shot blanks the screen for ~6 s.
Re-run after any change to the menu. Not covered: the brightness effect
itself (the site's slider draws it, see above), the clipboard panel, and
anything behind a permission.

### BetterDisplay follow-ups (2026-11-22) — built, NOT yet released or verified on the glass

Daniel asked for a comparison with BetterDisplay and then for every
recommendation from it. What landed, in that order:

1. **Rating prompt asks trial users too** (`ReviewPrompt.shouldAsk(license:)`):
   anything but `.expired`. The store had 0 ratings. Only reachable now that
   the trial (14 days) is longer than the 7-day usage bar.
2. **Boost coverage research** — `docs/boost-coverage.md`. BetterDisplay's four
   methods, what a non-gamma-table path would cost (capture-and-remap), and the
   order to act in. **External HDR monitors already qualify in code**
   (`supportsBoost` is just `potentialHeadroom > 1.0`) but are untested.
3. **Extra Dim is free.** `idleScale(extraDim:)` lost its licence argument; the
   1.0 cap is what stops a free feature becoming a free boost. Warmth stays Pro.
   Paywall, welcome, site, listing and support copy updated. **Verified on
   hardware**: Extra Dim 0.6 reads back 0.7928 (= 0.6^(1/2.2)) on an expired
   trial; boost on lifts past it, off returns to 0.7928 rather than ColorSync.
4. **Shortcuts actions + URL scheme.** `BoostAutomation.swift`,
   `BoostIntents.swift`, `CFBundleURLTypes` in Info.plist,
   `AppDelegate.application(_:open:)`. Verified: an Xcode build extracts all
   three intents and three App Shortcuts into `Metadata.appintents`.
   **Links verified on hardware 2026-11-22** (Xcode debug build, M1 Pro,
   results read back with `CGGetDisplayTransferByTable` from another process —
   that *does* see our tables): on / off / toggle; on-while-on and
   off-while-off change nothing; unknown links ignored; expired → `needsPro`
   with no paywall; forced no-headroom → `noHeadroom` with no alert; a link
   that cold-launches the app is queued until the menu exists, then runs.
   That run found a real bug, now fixed: an `on` waiting on the licence check
   could be overtaken by a later `off` (off, on, off, on ran as off, off, on,
   on), so `BoostAutomation` now runs commands strictly in arrival order.
   Two batches before the fix also took 5–6 s to run; after it, ~60 ms. The
   cause of the delay was found 2026-12-20: the render loop starving the
   main queue (see the 30 Hz gotcha). **Shortcuts app itself not run**:
   the unsigned debug build cannot reach `linkd` (`NSCocoaErrorDomain 4097`
   in the log), so test the actions in a signed build. The scheme could only
   be driven with `open -a <build> <url>`: LaunchServices would not route
   `maxcandela:` to a build in /private/tmp while the installed 1.1.8 (no
   scheme) owns the bundle ID.
5. **Six listing localizations** — `docs/app-store-listing-localized.md`
   (ja, de-DE, fr-FR, ko, zh-Hans, es-MX), drafted by Claude, no prices, each
   says the app is English-only. Need a native read before submitting.
   `check-listing-lengths.py` takes the file as an argument.
6. **`/betterdisplay-alternative/`** — comparison page, in the sitemap and the
   footer. Every BetterDisplay claim is sourced and dated in the file's header
   comment; re-check them before any edit. Checked in Chrome at desktop width
   and at 390 px (in an iframe — the window would not resize): the table's
   520 px floor hid the BetterDisplay column on phones, so under 600 px it now
   shrinks to fit. No page on the site overflows sideways at 390 px.
7. **Trial 5 → 14 days** (`StoreManager.trialDays`). `/terms` bumped to
   November 22, 2026 (material change), and its "continued use" bullet now
   names Warmth and the Pro tools, not just the boost.

`docs/app-store-listing.md` (and the localized file) describe **2.1.4 (24)**,
written as the update from 1.1.8. **The site went live with all of this on
2026-11-22** (merge `ee78141`, Daniel's call, knowing the store still had
1.1.8): until 2.1.4 is approved, maxcandela.com describes features the store
build does not have.

### Ten more tools (2026-11-22) — built, unit-tested, menus seen; NOT used on the glass

From the research in `reports/Menu bar tools to add next.md` (ranked list,
sources, and the "don't build" list with reasons). Built by seven parallel
builders in private copies, merged here; `swift test` = **299 tests, 0
failures** (302 with the Menu Layout tests). Every menu was captured from the real app (screenshot mode) and
renders; nothing beyond that has been clicked through.

| Tool | Tier | Files | New entitlement / prompt |
|---|---|---|---|
| Focus (work/break cycles, menu-bar countdown) | free | `FocusTool`, `ToolClock` | none |
| Breaks (look-away reminder panel) | free | `BreaksTool`, `BreakPanel` | none — counts screen time via lock/sleep/screensaver notifications, not input |
| Scratchpad | free | `ScratchpadTool`, `ScratchpadPanel` | none |
| Calendar (month grid; events Pro) | free | `MonthCalendarTool`, `MonthGridView`, `MonthLayout`, `CalendarAccess` | none (shares Next Meeting's store) |
| Desktop (Hide Desktop Icons, Hide the Notch) | free | `DesktopTool`, `OverlayWindow` | none; a photo wallpaper outside the container is unreadable → plain colour |
| QR Code from Clipboard (in Generate) | free | `QRCode` | none |
| Screenshot + markup editor | Pro | `ScreenshotTool`, `ScreenCapture`, `CaptureOverlay`, `Annotation*`, `ScreenshotEditor`, `ImageExport` | `files.user-selected.read-write` (Save…) |
| Scan QR Code from Screen | Pro | `ScreenTextTool(reading: .codes)` | none (Screen Recording, as before) |
| File Shelf (+ convert, merge PDFs) | Pro | `FileShelf*` | `files.user-selected.read-write` (output goes where a save panel / folder picker says — see the 2.4.5(i) note below) |
| Dim Background Windows | Pro | `WindowDimmerTool` | none *if* window bounds stay readable without Screen Recording — undocumented; fails safe ("Paused") |
| Bluetooth quick-connect | Pro | `BluetoothTool`, `BluetoothCentral` | `device.bluetooth` + `NSBluetoothAlwaysUsageDescription`; battery only via GATT Battery Service (AirPods/Magic devices show none) |
| App Volume (per-app 0–200%) | Pro | `AppVolume*`, `ProcessTap` | `device.audio-input` + `NSAudioCaptureUsageDescription`; Core Audio process taps, macOS 14.2+ (`isSupported` hides it below). **Unproven sandboxed** — run the spike first: `scripts/spikes/tapspike/run-sandboxed.sh` |

**File Shelf has no pre-set save location (2026-12-02).** 2.1.4 (24) was
rejected on 2026-12-01 under **Guideline 2.4.5(i)** for writing conversions
to ~/Downloads ("have the user choose … using standard Open/Save dialogs").
Convert and Merge now ask every time, as a sheet on the shelf
(`FileShelfPanel.chooseDestination`): an `NSSavePanel` for one output, an
`NSOpenPanel` folder picker for several images (unique names there, never
overwriting). `files.downloads.read-write` is **gone** from the entitlements
— do not add it back, and do not add a "default folder" either; a folder the
user picked once and we remember would be arguable, a folder we chose is
what got rejected. Build + 305 tests pass and the Release build's signed
entitlements were checked. *(Clicked through 2026-12-14 on the store build:
a file dragged from Finder lands on the shelf, Convert ▸ JPEG… opens the
save sheet on the non-activating panel, the sheet **takes typing**, Save
writes the file and the shelf reports "Saved 1 file to Documents".)* Resubmitted
as **2.1.6 (26)** (Daniel's numbers; build 25 is taken in App Store Connect). Reply text in
`docs/app-review-reply.md`.

`ScreenTextTool`'s region overlay moved to `CaptureOverlay` and captures now
exclude our own windows via the SCK filter (the 120 ms sleep is gone).
`MenuTool` gained `isSupported`. The paywall text lists every Pro tool.

- **Gated out where they can't work (2026-11-22)** — each tool's
  `isAvailable` skips all setup (no hot keys, no status items) and
  `isSupported` drops it from the menu:
  - **Window Snapping: hidden in every sandboxed build.** Apple DTS: the
    Accessibility API it moves windows with is not sandbox-compatible and no
    entitlement fixes it (forums 820594, 854711; 794253 shows the failure).
    Not tested on hardware — the gate rests on Apple's word. Re-test:
    `defaults write <bundle id> com.maxcandela.windowSnapInSandbox -bool true`.
  - **Hide Menu Bar Icons: hidden on macOS 27+ when sandboxed** (Hidden Bar's
    App Store listing says the sandbox blocks the technique there; 27 has a
    native overflow). Kept on 26 and earlier. Re-test on 27:
    `com.maxcandela.menuBarHiderOn27`.
  - The paywall's Pro list is built from the tools actually present
    (`MenuBarController.proToolList`), so a hidden tool is never sold.
  - Verified by capturing the real menu with `APP_SANDBOX_CONTAINER_ID` set:
    Window Snapping gone, Hide Menu Bar Icons present, flat menu 973 pt.
- **Dim Background Windows works without Screen Recording on macOS 26**
  (measured 2026-11-22, macOS 26.6.2): a sandboxed probe app with no Screen
  Recording grant got PID, layer, bounds and owner name for every other
  app's window (window *titles*: 1 of 7). macOS 27 untested.
- **App Volume:** the spike's read-only `list` mode runs sandboxed (devices
  and the process list visible). The tap itself is still unproven — it needs
  audio playing and a human to answer the System Audio Recording prompt:
  `scripts/spikes/tapspike/run-sandboxed.sh list` to find a PLAYING pid,
  then `… <pid> 150 15` (+7 dB for 15 s). Its header lists every check.
- **Menu Layout is a user choice** (Options ▸ Menu Layout, `MenuLayout` in
  `MenuGroups.swift`). **"All Tools in One List" is the default** (Daniel's
  call, 2026-11-22, over the recommendation): 1,018 pt since Extra Dock —
  taller than the space under the menu bar on a 14″ MacBook Pro (~949 pt)
  or 13″ Air (~923 pt), and since 2026-12-14 on a 16″ MacBook Pro at its
  default scaling too (captured: a half-cut Legal row and a scroll arrow),
  where macOS scrolls it and Options/Legal/Quit drop below the fold (the
  reachability App Review raised in the 1.0.4 rejection — mention the
  setting in the review notes). "Grouped by Category" is five rows
  (`MenuGroup`), 506 pt, fits every Mac.
  Switching re-lays-out live (`reinstallToolSection`); tool rows are reused,
  so each must leave its old menu first. `MenuGroupsTests` fails if a tool
  in `tools` has no group. DEBUG: `MAXCANDELA_MENU_LAYOUT=flat|grouped`,
  `MAXCANDELA_SHOT=group:time` (open one group), `MAXCANDELA_SHOT_RELAYOUT=1`
  (exercise the re-layout before capturing).
- **Site, both listing drafts and `/privacy` now describe this release**
  (2026-11-22): 27 tools, 14 free; Window Snapping removed everywhere; new
  permissions disclosed; App Review notes cover the four new entitlements.
  **Deployed 2026-11-22** (Daniel merged to main ahead of the 2.1.4 review).
  Click through every new tool on real hardware and **cut the card (site +
  listings) for any that fails** — the copy is ahead of the evidence for most
  of them. Still console-side: the App Store **privacy label** needs
  the new data types reviewed, and the localized drafts need a fluent reader.
- New DEBUG flags: `MAXCANDELA_FAST_TIME=60` (Focus/Breaks clock ×60),
  `MAXCANDELA_FORCE_NO_WINDOW_BOUNDS=1` (dimmer fail-safe path).
- **Search Tools… (2026-12-13)** — first row of the Tools section in both
  layouts (⌘F in the open menu), plus opt-in ⌃⌥⌘Space (Options ▸ "Shortcut
  ⌃⌥⌘Space Opens Search Tools", off by default like every global chord).
  Additive: the menu itself is unchanged except that row. The index is the
  menu, so a new tool row is searchable with no extra work. `showMenu()`'s
  per-open refresh is now `prepareMenuForOpening()`, shared with the panel.
  The flat menu grew one row, to 997 pt (it was 973): the store
  screenshots, the site's menu capture (`MenuMock` 278×997, `.menu-shot`
  margin −434 px so the hero keeps its height; 278×1018 / −455 px since
  Extra Dock) and og.png were re-made
  2026-12-14.
  **Seen on screen** (debug build, 2026-12-13): opens, takes typing, "upper"
  narrows to Clipboard ▸ UPPERCASE. Not seen: ⌘F inside the open status
  menu, the ⌃⌥⌘Space chord, a locked row's paywall from the panel.
- **App Volume filed Chrome under a helper (fixed 2026-12-13).** Chrome's
  "Aperitif" helper (`com.google.Chrome.helper`) runs with the *accessory*
  activation policy, so it counted as an app of its own and Chrome's sound
  showed as "Google Chrome Helper (Aperitif)". `AppVolumeModel.appBundleIDs`
  now drops an accessory app whose bundle ID extends another running app's;
  regular apps keep their row (Chrome Beta beside Chrome).
- A sandboxed test copy can be made from the Xcode Debug build: copy the
  .app, set `CFBundleIdentifier` to `com.maxcandela.MaxCandela.sandboxtest`
  (own container — never the store app's), then
  `codesign --force --deep --sign - --entitlements Resources/MaxCandela.entitlements`.
  **Since the widgets (2026-12-19) the Xcode build has a widget extension
  inside** (`Contents/PlugIns`), and `--deep` would stamp it with the app's
  entitlements. For a copy without widgets, delete `Contents/PlugIns` before
  signing (the feed is then inert); for one with them, use
  `scripts/smoke/widget-test-copy.sh`. Not tried: an ad hoc copy that still
  has the extension.

### Extra Dock (2026-12-14) — built, smoke-tested on the sandboxed test copy

Daniel's request: an extra dock, on this screen or a second one, with
bookmarks you click. His choices: **Pro**; pinned items **and** open apps
(after a divider, like the Dock); floating, dragged anywhere by its
background; **Hide at the Screen Edge**; one opt-in **⌃⌥⌘D** that shows it
(or calls it out from its edge) and hides it. Windows & Desktop group.

- **No new entitlement, no prompt.** Apps open through Launch Services
  (`NSWorkspace.openApplication`, `activates = true`), which also brings a
  running app forward — `NSRunningApplication.activate` is unreliable from
  an inactive app since macOS 14. Files and folders are pinned with File
  Shelf's read-only `ShelfBookmark`; websites are an address (http/https
  only, `DockModel.websiteURL`) shown as a coloured letter tile — no
  favicon fetch, so no site is contacted until clicked. Apps are found by
  bundle ID first, bookmark second.
- **Auto-hide** snaps to the nearest *free* edge — bottom, left or right,
  never top (menu bar) and never an edge another display touches
  (`blockedEdges`: the pointer runs across those, so the dock could never be
  called back) — and polls `NSEvent.mouseLocation` at 10 Hz in `.common`
  mode while on (no event tap, no Accessibility). Out on a 3 pt strip at the
  edge under the dock; away 0.5 s after the pointer leaves, never while a
  right-click menu is open or an icon is held.
- Pinned icons reorder by dragging; an open app dragged into the pinned part
  is kept there (`DockGeometry.pinnedEnd`). Apps, files, folders and web
  links can be dropped on it; right-click: Open, Show in Finder, Copy
  Address, Keep in Dock, Remove. Pins live in `com.maxcandela.dock.*`
  defaults; capacity 40.
- **Presses track themselves — do not go back to
  `isMovableByWindowBackground`.** With it, macOS took any press that began
  to move — on an icon too — as a window drag before the icon saw it, so
  icons could never be reordered (a still click got through, which hid it).
  Now `DockItemView.mouseDown` and `DockStripView.mouseDown` (→
  `ExtraDockPanel.trackMove`) each follow the press to its release with
  `nextEvent`. Found by the smoke test, 2026-12-14.
- **Grab handle on hover** (Daniel, 2026-12-14: "hard to move around"): an
  18 pt grip grows out of the bar's left end (top when upright; the other
  end where the screen edge leaves no room) while the pointer is over it,
  and goes 0.5 s after it leaves. It grows *outwards*, so no icon moves under
  the pointer, and `ExtraDockPanel.frame` never includes it — placing,
  snapping and saving work on the bar alone; only auto-hide's "is the
  pointer on the dock" check uses `outerFrame`. The 8 pt around the icons
  still drags the bar too. It goes back on a 0.25 s pointer check
  (`handleWatch`), not on `mouseExited`: an exit that happens while an alert
  or menu is up is never delivered, and the handle stayed out.
- **Closing it was not discoverable** (Daniel, 2026-12-14: "how to close
  dock?"): the row was "✓ Show Extra Dock" beside "✓ Show Open Apps". It is
  now named for what a click does — "Show Extra Dock" / "Hide Extra Dock",
  no tick — and the dock has its own right-click menu (Add App…, Add Folder
  or File…, Add Website…, Show Open Apps, Hide at the Screen Edge, How to
  Use…, Hide Extra Dock), on the bar and the handle; every icon's menu ends
  with Hide Extra Dock. Hiding is never Pro-gated.
- **How to use it** (`ExtraDockTool.helpText`, tested): what goes on it, how
  to add, remove, rearrange, move and hide it. Shown once, the first time
  the user puts the dock up (`com.maxcandela.dock.helpSeen`), and from
  "How to Use the Extra Dock…" in both menus. `/support` has a matching
  entry, going live with the 29/15 site update (see AI Usage).
- **Seen on the sandboxed test copy, 2026-12-14:** the handle comes out on
  hover, goes ~1 s after the pointer leaves, and drags the dock; the bar,
  handle and icon right-click menus list the rows above; Hide Extra Dock
  from the bar's menu, then the menu row reads "Show Extra Dock" and brings
  it back; How to Use opens the help. 7-extra-dock.png re-captured with the
  new rows.
- **The icon name is also hidden by a pointer check** (0.25 s, while shown):
  once, after a right-click changed the pins, the icons were rebuilt under
  a still pointer and the name stayed up with the pointer gone.
- **Smoke-tested 2026-12-14 on the sandboxed test copy with the real pointer
  and keyboard:** clicking icons brings apps forward and opens a pinned
  file (Preview) and site (browser) from the sandbox; drag-reorder both
  ways; an open app dragged into the pinned part is kept; the bar dragged
  by its background moves and saves its place; right-click Remove, Keep in
  Dock, Copy Address, Show in Finder; Add Folder or File… (open panel) pins
  a bookmarked file; a file dragged from Finder lands where dropped; Icon
  Size (48/60/72 pt bars); Vertical; Hide at the Screen Edge at the bottom,
  left and right — the pointer at that edge calls it out, it slides away
  ~0.75 s after the pointer leaves; ⌃⌥⌘D turns it off/on, and calls it out
  for 3 s when hidden; Search Tools finds every row. **Not seen:** a link
  dropped from a browser, a second display, full-screen Spaces.
- In the 2.1.9 listing (29 tools, 15 free) and the store screenshots
  (7-extra-dock.png, from screenshot mode's `presentForScreenshot`: Apple's
  apps, two folders and the site, in memory only). On the site since the 29/15
  update (Pro list, pricing, FAQ, `/privacy`).

- **Fixes of 2026-12-18 (in build 30, not in build 29):**
  - **The dock has a home.** `home` is the frame the user last gave it,
    saved as `com.maxcandela.dock.origin` = [x, y, width, height] (build 29
    saved [x, y] only; `settleHome` gives those a size). Only the user
    changes it (`keepPlace`, after a drag or a setting change), and every
    layout is worked out from it: `DockGeometry.screen(for:screens:)` picks
    the display its centre is on, or the nearest while that one is
    unplugged; `placed(size:vertical:home:screen:)` keeps the same centre,
    clamped into that screen; `hidingEdge(saved:home:screen:screens:)`
    keeps the saved edge while it is free on that screen, else the free one
    nearest the home (`blockedEdges`, as before). Before, each resize
    started from the last result: the dock crept along as apps opened and
    closed, and stayed on the main display once its own had been unplugged
    for a moment.
  - **Pins follow a moved or renamed item.** `location(of:)` resolves the
    bookmark again whenever nothing is at the known path (also a drive
    plugged in later); an item in the Trash counts as missing
    (`DockModel.isInTrash`).
  - **When Pro lapses**, `unload()` also stops the auto-hide pointer check;
    left running, it kept bringing the dock back from its edge.
  - `submenu.autoenablesItems = false`, or AppKit re-enabled Vertical while
    the dock hides at an edge. A rebuild that arrives while an icon or the
    bar is held waits (`panel.isBusy`), or the dock jumped back to where
    the drag began. `DockModel.websiteURL` refuses bare text with a user
    part ("mailto:me@example.com" read as a login at example.com).
  - Covered by `ExtraDockTests` (geometry and model only). Seen on the
    debug copy 2026-12-18: the dock kept its place over three restarts, and
    Vertical is disabled while it hides at an edge. **Not seen:** a second
    display, a pin moved in Finder, a lapse with the dock hidden.

### AI Usage (2026-12-14) — built and tested; NOT yet used with a real key

Daniel's request: an AI usage indicator in the app — "open ai claude
openlama google and more", linked by the user. **Free** (Daniel's call,
2026-12-14), in Devices & System; with Extra Dock the toolbox is 29 tools,
15 free. The site was moved to 29/15 ahead of 2.1.9's approval (Daniel, 2026-12-14, after submitting 2.1.9: "ok deploy") —
deployed the same evening (merge `f451427`), checked live.

- **Only documented usage APIs**, each with its doc URL beside its parser in
  `AIUsage.swift` (researched from official docs 2026-12-14):
  OpenAI `/v1/organization/costs` + `/usage/completions` (**Admin key**,
  org owners only, dollars as numbers); Anthropic legacy
  `/v1/organizations/cost_report` + `/usage_report/messages` (**Admin key**
  `sk-ant-admin01-`, org admins only — on an individual Console account
  ("<name>'s Individual Org") platform.claude.com/keys/admin-keys renders
  "Page not found" (seen 2026-12-14 on Daniel's account; Settings ▸
  Organization offers "Convert to team"), so Claude's "Get a key" button
  opens **Settings ▸ Organization**, where Anthropic's docs start.
  **Tried and ruled out 2026-12-14:** a personal API key with **Scope:
  Organization** (Keys ▸ API keys ▸ Create key ▸ Somewhere else), which
  Anthropic's usage-cost-api page lists as accepted, gets **403 "Missing
  permissions"** from the usage API on an individual account. So for an
  individual account, converting to a team organization really is the only
  way. (Daniel's Console org was converted the same day, as the team
  "Nelera"; every test key made along the way has been deleted.) Since then a 403 with a body shows the provider's own sentence
  (`AIUsageError.denied`) instead of our generic hint; cost is a **decimal string in cents**, only
  finished UTC days; header `anthropic-version: 2026-10-21`, the value every
  example in those docs sends); Ollama local `/api/ps` + `/api/tags` on
  `http://127.0.0.1:11434` (no key; Ollama keeps no usage history) and
  Ollama Cloud `ollama.com/api/balance` + `/api/usage`; OpenRouter
  `/api/v1/key` (+ `/credits` for a management key); DeepSeek
  `/user/balance`; Kimi `api.moonshot.ai` / `.cn` `/v1/users/me/balance`.
- **Deliberately absent** (no documented API for a key a normal user can
  make): ChatGPT Plus/Pro and Gemini-app limits; Groq;
  Perplexity; Mistral below Enterprise; Together (admin org key). Possible
  later: xAI (management key + team_id), Fireworks (account_id), GitHub
  Copilot (self-paid plans only). "About These Figures…" says so. Claude
  Pro/Max limits were on this list until 2026-12-19: they have no API, but
  Claude Code hands them to a status line ("Claude plan limits" below). Claude
  Code's row still links to claude.ai/settings/usage — Claude in Chrome
  refuses claude.ai Settings pages, so check that link by hand.
- **OpenCode was looked at and dropped (2026-12-19).** Daniel asked why
  OpenCode shows usage and we can't: it sends the requests itself, counts
  the tokens each reply reports, and prices them from models.dev's public
  list — its dollars are an estimate, and it has no plan percentage either
  (its binary contains no `five_hour` / `seven_day` / `oauth/usage`).
  Reading its database (`~/.local/share/opencode/opencode.db`,
  `session_message.data` → `$.cost`, `$.tokens.*`; matched `opencode stats`
  to the cent) would help only people who use OpenCode. Not built; don't
  re-propose it as the answer to "show my Claude usage".
- **Claude Code on This Mac (2026-12-14, Daniel: "usage this week this
  hour")** — the one non-API source. `ClaudeCodeUsage.swift` reads Claude
  Code's own JSON-lines logs (`projects/**/*.jsonl` under the `.claude`
  folder the user picks in an open panel; security-scoped bookmark under
  the existing user-selected-files entitlement — read-only until
  2026-12-19, read-write since, for plan limits — **no new
  entitlement**). Rows: last hour / last 5 hours / last 7 days (input incl.
  cache reads · output) and replies in 7 days; the logs give tokens, never
  a % of the plan (that comes from the status line: next bullet).
  **Undocumented format**,
  learnt from the logs on the dev Mac: one reply = several lines with one
  `message.id` (dedupe across files, largest figure per field), timestamps
  out of order within a file. Incremental: each file is read once, then
  only appended bytes; files untouched for 7 days are skipped. Measured on
  the dev Mac (5.6 GB of logs, 1.7 GB touched in 7 days, 6.1 B tokens a
  week): first read **2.3 s**, later reads **0.03 s** — it was 8.6 s with
  JSONSerialization, ISO8601DateFormatter and memmem; `ClaudeCodeLine`
  (field-only reader), `utcDate` and the `_`-anchored search replaced
  them, and the field reader matched full parsing on all 80,747 real reply
  lines. Pinned, it re-reads every 60 s (`pinnedEvery`). **Verified
  2026-12-14 on a sandboxed test copy:** the open panel opens inside
  `.claude`, Choose links it, the row filled in ("52M last hour · 6.1B in
  7 days"), and the bookmark survived a relaunch with no prompt.
- **Claude plan limits (2026-12-19, Daniel: "yes lets do this")** —
  `ClaudePlanLimits.swift`. The 5-hour and weekly percentages of a Claude
  Pro / Max / Ultra plan, which are Anthropic's own figures. Source: the
  JSON Claude Code hands its **status line** command
  (`rate_limits.five_hour` / `seven_day`: `used_percentage` 0–100 and
  `resets_at` in Unix seconds; `spend_limit` behind a Claude apps gateway)
  — code.claude.com/docs/en/statusline, read 2026-12-19. Present only for
  subscribers, and only after a session's first API response.
  - **One click: the app installs it (Daniel, 2026-12-19: "Let's do one
    click", knowing the App Review risk).** It was first built as a command
    the user pasted into Terminal, because an App Store app that sets up a
    script for another app to run outside the sandbox invites a rejection.
    Daniel chose the click and the risk; don't switch back to the paste
    unasked. Claude Code ▸ Show Plan Limits… explains, and its **Turn On**
    button calls `ClaudePlanLimits.turnOn(in:)`: it saves
    `maxcandela-limits.sh` in the linked folder, adds `statusLine`
    (`sh '<folder>/maxcandela-limits.sh'`, single-quoted) to
    `settings.json`, and saves an empty `maxcandela-limits.json` so the row
    says "waiting for Claude Code's next reply" straight away. Same rules
    as the paste: a status line already there is never replaced (the user
    is shown the line to add to theirs, with a Copy Line button), a
    settings.json that isn't a plain JSON object is never touched (the
    entry to add by hand is shown), and settings.json is written through,
    so a symlinked one stays a link. **settings.json is edited as text**
    (`JSONObjectText`): only the `statusLine` member is added or taken out,
    every other byte (key order, spacing, escapes) stays as written, and
    the result is parsed back and checked before it is written
    (`SettingsUnchanged` otherwise). JSONSerialization would reorder the
    user's keys. MaxCandela never runs the script; Claude Code does.
  - **Write access.** New Claude Code links save a **read-write**
    security-scoped bookmark (`ShelfBookmark.make(for:readOnly: false)`;
    the entitlement was already `files.user-selected.read-write`, so **no
    new entitlement**). A link saved read-only (2.1.9 / 2.1.10 builds), or
    a picked `projects` folder whose parent the sandbox won't open, fails
    with a permission error; the app then shows the open panel once more
    ("Allow", only a folder with `projects` inside is taken) and keeps that
    read-write link (`ClaudeCodeLogReader.relink`). If writing still fails
    (e.g. a settings.json linked in from outside the folder), the failure
    dialog offers the old Terminal commands (`setupCommand` /
    `removalCommand`), which is all they are used for now.
  - **The script merges, it does not overwrite.** Every open session runs
    it with the figures *that session* last received, and Claude Code
    re-runs idle sessions (a window's reset time passing, a prompt cache
    expiring, `refreshInterval`), so a plain overwrite would put hours-old
    percentages over fresh ones. Per window: a later `resets_at` (by more
    than 60 s) is a new window and wins; within one window the higher
    figure wins; a session's own newer report always replaces its earlier
    one. Needs `/usr/bin/jq`, which macOS 15+ includes (our minimum is
    15.6). ASCII only and no "!" anywhere — it is pasted into an
    interactive zsh or bash, which would try history expansion — and it is
    wrapped in `/bin/sh <<'…'`. fish has no here-documents and can't take it.
  - **Menu:** the limit rows sit above the token rows ("5-hour limit — 24%
    used · resets in 2 h"), the row reads "Claude Code — 5-hour 24% ·
    weekly 41%", the pinned figure is "24%" ("wk 41%" when no 5-hour
    window is running). A window whose reset time has passed says only
    "reset 40 min ago": what was used since isn't known until Claude Code
    replies again. `AIUsageReport.hasPlanLimits` turns the row from "Show
    Plan Limits…" into "Turn Off Plan Limits…" (`turnOff(in:)`: our status
    line out of settings.json, script and figures deleted; someone else's
    status line is left alone and they are told to remove their added
    line), and Unlink gains "Unlink and Turn Off Plan Limits" (turned off
    first, while the link still opens the folder), because the status line
    outlives the link.
  - **Verified 2026-12-19 (one click):** 383 tests, `swift build`, and an
    Xcode Debug build. The new tests run `turnOn` / `turnOff` in a
    throwaway folder whose path holds a quote and a `$`, then run the
    status line command written into settings.json through /bin/sh with
    sample input; check the file byte for byte before and after (Turn Off
    gives back the original exactly); and cover another status line,
    comments in settings.json, none or a blank one, `"statusLine": null`,
    a symlinked settings.json and a folder that can't be written (a
    permission error, nothing changed).
    **`MaxCandela.xcodeproj` was stale:** it predated
    `ClaudePlanLimits.swift`, and the Xcode build failed until
    `xcodegen generate` was run — run it before archiving 2.1.11.
  - **Verified 2026-12-19 (paste, now the fallback):** the setup
    command, script and removal command run through /bin/sh and zsh in a
    throwaway folder (skipped where /usr/bin/jq is missing). Both commands
    typed and bracket-pasted into interactive zsh and bash 3.2 on a pty —
    pace the input when repeating this: 3 KB written at once overflows the
    terminal's input buffer and looks like a broken command. On a renamed
    debug copy with a stand-in folder: the rows, "Claude Code 24%" beside
    the icon, and the setup, removal and unlink dialogs (opened, read,
    cancelled).
  - **Not verified:** **the click in the sandboxed build** — whether the
    read-write bookmark survives a relaunch and lets Turn On write into
    `.claude`, and the re-ask panel for a read-only link. A sandboxed test
    copy (`com.maxcandela.MaxCandela.planlimitstest`, its own container, so
    it can't touch the real `.claude` through an older test copy's link)
    and a stand-in folder were ready, but the Mac's screen was locked, so
    no menu or open panel could be driven. Also: figures from Claude Code
    itself — no status line has been installed on the dev Mac, because
    that changes Daniel's own Claude Code settings; whether an open Claude
    Code session picks up the new status line without a restart; whether
    `resets_at` is stable within a window (the 60 s tolerance is a guess);
    the dialogs' look since the change.
  - **Before it ships:** it is in no uploaded build (2.1.10 (30) predates
    it), so it needs 2.1.11 (31). `/privacy` (the Claude Code sentence),
    `/support`, the home page's AI Usage line and both listing drafts say
    "Claude Code's tokens" and nothing about plan limits; `/privacy` must
    now also say that MaxCandela writes in the .claude folder when the user
    turns plan limits on (it does since 2026-12-20, and the App Review
    notes in the 2.1.11 record say what Turn On writes). App Review notes: say what Turn On writes (a
    status line entry in Claude Code's settings.json and a small script
    Claude Code runs, only after the user clicks Turn On, in the folder the
    user picked) and that Turn Off removes it.
- **Keychain reads never prompt** (2026-12-14, Daniel: it should ask only
  when he links). An item's access list names the build that saved it, so
  any other build (test copies, debug builds) got macOS's Keychain prompt
  on every menu open. `KeychainStore` now reads and deletes with
  `SecKeychainSetUserInteractionAllowed(false)` (deprecated — three
  warnings — but the switch the file keychain obeys;
  `kSecUseAuthenticationUIFail` is ignored there and prompted anyway) and
  reports a locked item as "key locked". Only `write`, at link time, may
  still ask. Deleting another build's item: one saved by an earlier
  sandboxed test copy was deleted quietly; one saved by an unsigned CLI
  tool was refused (-25244, prompts allowed or not).
- **Unlink asks first and says what it can't do** (2026-12-14, Daniel:
  unlinking should make the key stop working): "Unlink <provider>…" names
  what MaxCandela removes (Keychain item, Google sign-in + revoke request,
  the `.claude` bookmark) and that a pasted key **keeps working at its
  provider** until deleted there; "Unlink and Open Key Page" opens
  `revokePage` (Claude: keys/admin-keys). MaxCandela never deletes a key at
  the provider itself. If the Keychain item survives (`delete` → false),
  a second alert names it and opens Keychain Access. Seen on the sandboxed
  test copy: the dialog, Cancel keeping the link, and the `.claude`
  bookmark surviving a rebuild with a new signature.
  Every link dialog except local Ollama's ends with how to stop it later
  (`stopLaterNote`); Unlink says what to do on the key page (`revokeHow`:
  exact for Claude — ⋯ ▸ "Delete admin key" — generic for the rest, whose
  key pages weren't seen signed in). `/privacy` says so too (deployed
  2026-12-14, Daniel's OK). `/support` has a "How do I disconnect an
  account from AI Usage?" entry, published with the 29/15 site update
  (Daniel, 2026-12-14, after submitting 2.1.9: "ok deploy").
- **Gemini = Google sign-in**, not a key: Google has no usage endpoint for a
  Gemini API key. `GoogleUsage` does OAuth with PKCE (S256, no secret) via
  `ASWebAuthenticationSession`, an **iOS-type** client (Google's macOS
  guidance) and its reversed-client-ID scheme as the redirect — no
  listening socket, so **no new entitlement**. Scope `monitoring.read`;
  figures from Cloud Monitoring: `serviceruntime …/api/request_count` on
  `consumed_api` (service generativelanguage) and the BETA
  `generativelanguage …/generate_content_usage_output_token_count`.
  **Requests and output tokens only — Google exposes no spend there.** The
  client ID is `GoogleOAuthClientID` in Info.plist (empty ⇒ Gemini is not
  offered); DEBUG reads `MAXCANDELA_GOOGLE_CLIENT_ID`.
  **Console side done 2026-12-14** (Claude, at Daniel's request): Google
  Cloud project **`maxcandela`** (billing: "Firebase 결제", Daniel's
  choice), Google Auth Platform External, scope `monitoring.read`, iOS
  client "MaxCandela for Mac" (bundle `com.maxcandela.MaxCandela`, team
  YU66583SCF) — its ID is committed in Info.plist. **`monitoring.read` is a
  *sensitive* scope** (the console files it there). **Pushed to "In
  production", unverified, 2026-12-14** (Daniel's call, so 2.1.9 can ship
  Gemini; it was Testing before, where only listed test users could sign in
  and refresh tokens expired after 7 days). Until Google verifies the app,
  every user sees Google's "unverified app" screen and only **100 Google
  accounts, ever** (the cap never resets) can grant the scope — the
  Audience page shows the count. Verification: Google Auth Platform →
  Verification Center; needs the live privacy policy (Limited Use text is
  live since 2026-12-14), a demo video of the sign-in, up to ~10 business
  days. The consent screen's support email is Daniel's personal Gmail (the
  only choice offered) — move it to a Google Group or another account
  before verification.
  **Verified 2026-12-14 on a sandboxed test copy:** the sign-in opens in
  Chrome, Google accepts the custom scheme for an iOS client, the token
  lands in the Keychain, and the menu read "Gemini API — 0 requests this
  month" for project `maxcandela` **and** for the "Default Gemini Project"
  AI Studio made (`gen-lang-client-0615526776`), which does **not** have
  the Monitoring API enabled — so only *our* project needs it; users enable
  nothing. **Not verified: a non-zero figure** — no project here has
  Gemini traffic (console: none in 30 days), so a wrong metric filter would
  also read 0. Errors show Google's own sentence in the menu (`refused`).
- **Keys** live in the login Keychain (`KeychainStore`, service
  `com.maxcandela.ai-usage`, file-based keychain so `swift run` works),
  saved **only after the key has worked once**. `AIUsageClient` sends each
  key only to its provider's hard-coded https host; `SameHostRedirects`
  refuses cross-host redirects; ephemeral session. Nothing reaches us and no
  analytics event was added. **`/privacy` describes AI Usage since
  2026-12-14** (keys in the Keychain, sent only to the linked service; the
  Gemini sign-in's one read-only permission; Google's Limited Use
  statement, which Google's verification requires on the live policy) — it
  went in ahead of the release on purpose. **App Store privacy label:
  probably no change** — Apple counts data as collected only when it leaves
  the device so that *we or our partners* can access it beyond serving the
  request; keys and figures go only to the user's own provider and never
  to us. Re-read Apple's definition when submitting 2.1.9. Google consent
  screen branding (2026-12-14): home, privacy and terms links on
  maxcandela.com, authorized domain `maxcandela.com`, no logo (a logo forces
  verification).
- **Link dialogs carry a how-to** (2026-12-14, Daniel's request):
  `AIProvider.keySteps` — numbered steps per provider, shown under
  `linkExplanation` (`linkGuide`), and Gemini gets the same as a Continue /
  Cancel alert before the browser opens. Written from each provider's own
  docs; Claude's Console and AI Studio's API Keys page were also looked at.
  Every "Get a key" link is the page that provider's docs name (OpenRouter's
  is `openrouter.ai/keys`). Signed out, so **not seen with a real account**:
  OpenAI, OpenRouter, DeepSeek, Kimi, Ollama — their docs give the URL but
  few UI labels, so those steps stay generic on purpose. Google's
  unverified-app screen wording isn't documented either; the Gemini guide
  only says Google may show it.
- **Menu results must be delivered in the common run-loop modes**
  (`onMainRunLoop`): measured 2026-12-14, a 20 ms Ollama fetch delivered via
  the main actor reached the open menu only when it closed (the open menu
  holds the run loop in event-tracking mode). Same family as the timer
  gotcha below.
- **Verified:** 348 tests (fixtures are each provider's documented
  example); every live endpoint answers a fake key with 401/403 →
  "key rejected" (OpenAI, Anthropic, Ollama Cloud, OpenRouter, DeepSeek,
  Kimi on both hosts); a **sandboxed** copy with no ATS exception reads a
  stand-in Ollama on 127.0.0.1 and its row fills in while the menu is open;
  Keychain write/read/delete works inside the sandbox.
  **Not verified:** any figure from a *real* account (needs real Admin /
  API keys — the parsers follow the docs, not live answers), including a
  non-zero Gemini figure; the link dialog's look and paste; the pinned
  menu-bar figure over hours.

- **Fixes of 2026-12-18 (in build 30, not in build 29):**
  - **Two crashes.** `ClaudeCodeUsage.utcDate` refuses a timestamp with
    more than 18 fractional digits (`count <= 39`), which overflowed its
    digit reader. `JSON.number` returns nil for "nan", "inf" and anything
    of 1e18 or more, which crashed where the menu turns a figure into an
    Int.
  - **Memory.** `ClaudeCodeUsage` reads each chunk inside `autoreleasepool`;
    without it the first read held a week of logs at once (1.2 GB for
    1.1 GB of logs, per the code's own note of 2026-12-18).
  - **No more "$0.00" from an answer with no data:** OpenAI's and
    Anthropic's pages without a `data` list, and OpenRouter's key answer
    without `data`, are `AIUsageError.unreadable` ("Couldn't read the
    answer").
  - **Google:** a 429 or 5xx from the token endpoint is temporary
    (`.rateLimited` / `.badResponse`) and no longer reads as a refused
    sign-in. A Change Project that fails goes back to the previous project
    (`verifyGoogle(linking:previous:)`); a failed first link still signs
    out.
  - Tests: 370 in all. Still **not run against a real account**.

### Widgets (2026-12-19) — built, tested, placed from the test copy and seen (2026-12-20)

**A fifth widget, Switches, was added 2026-12-20** (Daniel: "a widjet with
some toggle … caffinate turn on off brighness turn on off kind of stuff"):
see "The Switches widget" at the end of this section. Where the text below
says four widgets, or that no widget has buttons, it describes the first
four as first built. **Since later that day Timer & Focus, System and AI
Usage have buttons too** ("Buttons on the other widgets", after the
Switches text).

Daniel: "lets now add widgets … show me when done". He named "the new claude
widgets"; those are Home Screen widgets that live in the Claude app on a
phone and can't be put into a Mac app, so he was asked and chose **Mac
widgets** (desktop / Notification Center, WidgetKit) for **all four**: AI
Usage, System, World Clock, Timer and Focus. All four tools are free, so the
widgets have no licence check.

- **Four widgets, one extension** (`WidgetExtension/`, bundle ID
  `com.maxcandela.MaxCandela.Widgets`). AI Usage (small / medium / large:
  rings for a Claude plan's 5-hour and weekly limits, figures for the other
  accounts), Timer & Focus (small / medium), World Clock (small / medium,
  first four cities), System (small / medium: CPU, memory, disk, battery).
  The kinds (`WidgetShare.Kind`) are how macOS remembers a placed widget:
  never rename one.
- **How figures reach them.** A widget is its own sandboxed process; it can
  open neither the app's memory nor its container. The app (`WidgetFeed`)
  writes one small JSON file per widget into
  `<group container>/Library/Application Support/Widgets/`, only when the
  content changed, and then asks WidgetKit for a reload. The System widget
  is fed nothing: it reads the Mac itself (`SystemStats`), and its CPU is the
  average since the widget last looked.
- **One new entitlement: the app group**
  `YU66583SCF.com.maxcandela.MaxCandela`, on the app and the extension.
  Team-prefixed on purpose: Apple's entitlement page (read 2026-12-19) says
  that form needs no registration and that macOS opens the container only
  for code signed by that team. Written out, not `$(TeamIdentifierPrefix)`,
  because the entitlements files also go straight to `codesign`.
  `testTheGroupIsTheOneBothEntitlementsFilesName` fails if code and files
  disagree. **This breaks the toolbox's "no new entitlement" habit**; Daniel
  picked the option that said so.
- **Reloads are rationed** (Apple: 40 to 70 a day for a widget that is
  looked at often), so nothing that moves by itself costs one:
  - Timer & Focus: the countdown's digits and its bar are kept moving by
    the system (`Text(timerInterval:)`, `MovingBar`); the timeline holds a
    picture only where the picture changes — a timer ending, "Time's up"
    for five minutes, the next two focus phase ends — three to five in all
    (see "A timeline is a handful of pictures" below). The app writes only
    what the widget can't work out: start, cancel,
    pause, resume, skip, stop, and a phase that started late because the Mac
    slept (`WidgetFeed.isNews`, 3 s tolerance).
  - World Clock: one picture per minute for two hours, then asked again.
  - AI Usage: a picture at each limit's reset; asked again every 30 min; the
    app's own reload requests are held to one per 15 min per widget unless
    the user just linked or unlinked something. **While an AI Usage widget
    is placed** (`WidgetFeed.placed`, from `getCurrentConfigurations`),
    AIUsageTool keeps *every linked* account fresh on the pinned cadence,
    not only the pinned ones.
  - System: every 15 min.
- **Times are clock times** ("resets 4:30 PM", "as of 2:32 PM"), never "in
  2 h": a picture stays up for minutes and a relative time would go stale.
- **At quit the countdowns are cleared** (they live in the app); after a
  crash the next launch clears them. AI figures stay, with their age.
- **Defaults Daniel didn't spell out, his to reverse:** a click on any
  widget opens MaxCandela's menu (`maxcandela://widget/<name>` →
  `MenuBarController.openMenuFromWidget`); the AI figures the menu shows are
  now also kept in a file in the group container (on the Mac only); no
  buttons in the widgets (starting a timer from one would be the next step).
- **A timeline is a handful of pictures — do not add one per minute
  (2026-12-20, Daniel: "5 seconds lag from start and cancel fix it").**
  Read from chronod's log of his clicks: the press itself (extension → app
  → answer) took 0.08–0.17 s; the wait was the timeline that follows it.
  Each picture in a timeline takes the extension 50–120 ms (SwiftUI
  archiving the view: render, accessibility, encoding — a `sample` showed
  nothing of ours), the system makes them for every placed size before it
  shows the first, and the extension works through requests one at a time,
  so a second click waits behind the pictures of the first. As first built
  the bars had a picture per minute: 63 for an hour's timer (5.3 s with a
  small and a medium placed), ~180 for a 90-minute focus session. Now
  `pictureDates` is `changeDates` with two focus phases ahead, and the same
  presses show in 0.2 s (cancel, pause, stop) to 0.7 s (start, resume),
  measured on the placed widgets. **Left as it is:** World Clock still
  makes 120 pictures (1.4 s a size, once every two hours); a click on any
  of our widgets that lands in that moment waits for it.
- **`MovingBar`** (WidgetChrome.swift) is the bar the system moves, so it
  needs no pictures: `ProgressView(timerInterval:)`, **used as a mask**.
  Shown as it is, it is useless on the desktop: while another window is in
  front, widgets are drawn without colour, and its track and fill come out
  the same — a full bar from start to end (seen). Tinted white, darkened
  and contrast-stretched (its own track is grey, not clear),
  `luminanceToAlpha()` makes it the opacity of our own fill over our own
  track. Seen on the placed widgets: 10% at 0:54 of a minute, 62% at 0:23,
  no reload in between; an untouched bar reads as empty. Off screen the
  control comes out as SwiftUI's "can't draw this" sign, so the renderer
  sets `WidgetDrawing.offScreen` and gets the still `Bar`. Not seen: the
  bar while the desktop is in front (full colour).
- **A widget fills its frame (2026-12-20, Daniel on the first placed ones:
  "so much dead space make the text bigger").** The first layouts were
  caption-size text over a `Spacer`. The rule is at the top of
  `WidgetChrome.swift`: type and rings are sized for the frame, and room
  left over is shared between the rows, never left in one block.
  - Sizes on the 16″ MacBook Pro, from chronod's log: small 164×164, medium
    344×164, large 344×344, corners 27.88 (a desktop widget's window is 16 pt
    larger). `render-widgets.swift` draws at exactly these.
  - `Ring` takes the room it is given and sizes its line and its figure from
    its diameter; `Spread` shares a column's height between its rows.
  - **`Gap`, not `Spacer`, between text in a column**, and `.rigid()` on
    text beside something that can give way (a ring, a large figure). With
    plain spacers the large AI Usage widget drew its rows at three quarters
    of their size between wide gaps: text with `minimumScaleFactor` shrank
    before the spacers gave anything up.
  - What each widget does with a lot of room: the large AI Usage list takes
    the largest of five settings that fits (`ViewThatFits`: large type with
    rows, ordinary type, fewer rows, none, small type); one account alone in
    the large size gets rings up to 132 pt and its rows; a single countdown
    in the medium size has the time left at the left and when it ends at
    the right; one city in the medium size has its weekday and date at the
    right; World Clock's type grows as cities get fewer.
  - A desktop widget is drawn **without colour** while another window is in
    front (the system's doing): the amber / orange / red of a ring is a
    shade of grey there. Nothing may depend on the colour alone.
- **The rows the AI Usage widget is handed are not the menu's**
  (`Account.rows(of:)` in `AIUsageWidgetFeed.swift`): a Claude plan's
  "… limit — 24% used · resets in 2 h" rows are dropped (the widget draws
  the limits from the figures, with a clock time), and a trailing
  ", resets / renews / unloads in 12 min" is cut from any other row, because
  it is wrong a few minutes after it was written. `detailRows` also leaves
  out the row that only repeats the large figure. Both tested, against the
  real Claude Code report.
- **Test copies get their own group** (DEBUG only,
  `WidgetShare.group(forBundleID:)`): a renamed copy
  (`com.maxcandela.MaxCandela.<x>`) uses `YU66583SCF.com.maxcandela.MaxCandela.<x>`,
  so sample figures never land where the real app's widgets read.
  `scripts/smoke/widget-test-copy.sh [--launch|--remove]` builds one
  ("MaxCandela Test"), signed with this Mac's Apple Development identity —
  an ad hoc signature has no team and the group stays shut. Nothing is
  registered with Apple. **The script also stops the copy's widget
  extension process** (since 2026-12-20): the system keeps that process,
  and after a rebuild it went on answering with the code it was started
  from — three rebuilds later the placed widgets still showed the first
  build's pictures, redrawn on request and all. If placed widgets don't
  show a change, look at the start time of `MaxCandelaWidgets` in `ps`
  before doubting the code. `scripts/smoke/render-widgets.sh` draws every
  widget in every size and state from the real view code into two pictures,
  without placing anything.
- **Verified 2026-12-19** (screen locked the whole time, so through the
  Accessibility API and files): 406 tests (407 since 2026-12-20); `swift build`; Xcode Debug and
  Release builds with the extension embedded (Info.plist, version, both
  entitlements read back; no DEBUG strings in the Release extension). On the
  signed test copy: `pluginkit` lists the extension; the three files appear
  in the copy's own group and the store group's folder was never created; a
  timer started, a focus session started, paused, resumed, skipped and
  stopped, and a city added and removed each changed the file as intended;
  a timer left by a killed copy was cleared by the next launch; the link a
  widget click sends opened the menu; the gamma table stayed at 1.0000.
  Layouts were read in the renderer's pictures, light and dark.
- **Seen 2026-12-20, after Daniel placed five from the test copy** (AI
  Usage large and medium, System medium and small, World Clock small; read
  from their windows with `screencapture -l <window id>`, which works while
  the desktop is covered): the gallery lists all four; the sandboxed
  extension reads the group's files, the battery and the disk (no sandbox
  refusal in the log); the World Clock moved from 2:03 to 2:04 by itself;
  after a rebuild every placed widget was drawn again by the new build
  without being asked (chronod: "Reload requested … for reason:
  extensionChanged", not counted against the budget), and the app's own
  reload request for AI Usage was accepted. `MAXCANDELA_WIDGET_SAMPLE`
  figures are renewed every 30 min, or the sample's 5-hour limit runs out
  two hours into a look.
- **Still not verified:** a click on a placed widget (only the link it
  sends was tried); a Timer & Focus widget placed while a countdown runs,
  and so whether the app's reload requests are honoured for a change the
  user makes; more than a few minutes of the per-minute pictures (Apple's
  text asks for entries about five minutes apart); a second display;
  anything with App Store signing. chronod's "Ignoring restricted or
  unknown extension <app>" is routine for an app with no widget placed (it
  is logged for Tailscale and Apple's Notes on this Mac too). **`--remove`
  of the test copy script was run by Daniel 2026-12-20 and checked:** no
  process of the copy or its extension, `build/WidgetTest` and
  `build/widget-dd` gone, no widget provider of ours in `pluginkit`, no
  Launch Services entry, the installed app untouched. Left behind, as the
  script says: the two sandbox containers (`….widgettest`,
  `….widgettest.Widgets`), and the group container's folder, emptied but
  not deleted (macOS keeps its metadata file). **The widgets he had placed
  stay on the desktop as empty tiles** (eight Notification Center windows
  still carried their names; captured, they are blank or a grey
  placeholder): they are removed by hand, Edit Widgets or a right-click.
- **The Switches widget (2026-12-20) — built, tested from the shell on the
  test copy; NOT yet pressed as a placed widget.** Tiles that turn tools on
  and off where they sit: Boost (Pro), Keep Awake, Extra Dim, Hide Icons
  (Desktop's curtain), Dim Windows (Pro), Extra Dock (Pro). Small shows the
  first four, medium all six. Which six, their order and the look were
  Claude's choice ("kind of stuff"), Daniel's to change. Mic mute was left
  out on purpose: it changes outside the app, and a tile that lies is worse
  than no tile.
  - **Switches (Icons Only)** (Daniel, same day: "make a version with only
    icons (a small version)"): a second entry in the gallery,
    `SwitchIconsWidget`, small size only, all six switches as icons two
    across and three down. Its own kind (`switch-icons`), because a kind is
    what the gallery lists; **the same file** (`Kind.source` /
    `fileName` → switches.json), the same provider and the same press.
    `WidgetFeed.setSwitches` asks for both kinds to be drawn again. A
    filled symbol and the lit tile say "on"; a tile carries its switch's
    name for VoiceOver. Read in the renderer's pictures, and chronod lists
    the kind for the test copy; not pressed as a placed widget either.
  - **How a press travels.** A widget's button runs in the *extension's*
    process (Apple, "Adding interactivity to widgets and Live Activities",
    read 2026-12-20), and everything a switch turns on lives in the app. So
    `WidgetPressIntent.perform()` (WidgetPress.swift) posts a
    **distributed notification** (`<app bundle ID>.widget.press`, the
    command as its object: "keepAwake|on|<id>"; no userInfo, which a
    sandboxed process may not send). `WidgetSwitchBoard` writes
    `received: <id>` into `switches.json` at once, does what was asked,
    then writes `answered: <id>`; `perform()` returns once it reads that
    (60 ms polls, 7 s). **Both fields keep the last 12 ids, not one**
    (`SwitchesWidgetData.noting`): three quick clicks overwrote each
    other's, two of them waited out the whole 9.5 s, and the system holds
    a widget's picture back for as long as a press on it is unanswered. The system redraws the widget when `perform()`
    returns, so whatever the press changed must be on file by then. Not
    *heard* within 1.2 s means the app isn't running: the extension starts
    it (`NSWorkspace.openApplication`, `activates = false`), waits for a
    new `session` in the file, and asks again (8 s). `received` is what
    tells "not running" from "running, but slow" (the boost asking the App
    Store, AI Usage fetching).
  - **Not `openAppWhenRun`**, the documented way to run an intent in the
    app: it brings the app forward on every press. Don't switch to it to
    "simplify".
  - **The observer must be the selector form with
    `.deliverImmediately`**: AppKit holds distributed notifications back
    for an app that isn't active, and a menu-bar app never is.
  - **A press follows the menu's rules, dialogs included**, but the answer
    is written first (`Entry.set` returns what to show afterwards): the
    offer for a Pro switch without Pro, the no-headroom explanation, the
    Extra Dock's first-use help. Off is never gated. The boost goes through
    `BoostAutomation.run`, so presses and links keep their order.
  - **A press can beat the launch licence check** (the widget starts the
    app and asks at once), and `ProGate` refuses everyone until it has
    run: the first version showed the offer to a paying user. Pro switches
    now `await proIsAllowed()`, and a tile is `locked` only once
    `licenceChecked`.
  - **Anything else that throws a switch** (menu, shortcut, link, licence,
    a timer running out) reaches the widget through
    `WidgetSwitchBoard.noteChange()`: called from `refresh()` and the
    tools, it compares with what the widget shows and writes once, 0.6 s
    later, so the 5 Hz menu ticker and a slider drag cost nothing. The
    file is written for every answer; a reload is asked for only when a
    tile changed (`SwitchesWidgetData.shown`).
  - Extra Dim as a switch goes between off and the level it last had
    (`ExtraDimSwitch`, first time 50%); the menu's slider is moved to match
    (`SliderMenuItemView.show`). Keep Awake from the widget is "until
    switched off"; a countdown started in the menu shows as "until 4:30 PM".
  - Any process on the Mac can post that notification, as any can open a
    `maxcandela://` link: `WidgetCommand(text:)` takes an exact command or
    nothing, and the licence rules apply as for a click.
  - **Verified 2026-12-20 on the signed, sandboxed test copy, with presses
    sent from the shell** (`scripts/smoke/widget-press.swift`; the screen
    was not driven): each of the six on and off, checked outside the app —
    Keep Awake's assertion in `pmset`, the boost at 1.8779 and back to
    1.0000, Extra Dim at 0.7928 (50%) and back, the curtain, dimmer and
    dock windows appearing and going. A press **posted from inside a
    sandbox** (an ad hoc sandboxed tool) arrives. A clean quit writes
    "not running, all off" and drops the assertion. With the app not
    running, the sandboxed tool started it without bringing it forward
    (Chrome stayed in front) and the Extra Dock was up **2.8 s** after the
    press. The boost switched by a `maxcandela://` link showed up in the
    file within 2 s. chronod lists the `switches` kind for the test copy.
    413 tests; the tiles were read in the renderer's pictures, light and
    dark.
  - **Not verified:** a press on a *placed* Switches widget — so: whether
    the widget extension's own sandbox lets it post and start the app (the
    stand-in was an app-sandboxed tool, not an extension); whether the
    tile lights at once and settles right; whether the system waits the
    2.8 s of a cold start or cuts `perform()` short (the tile would then
    correct itself with the app's next reload request). Also not seen: the
    menu's Extra Dim slider after a widget press (the status menu is only
    in the Accessibility tree while open), a locked tile's offer, the
    no-headroom alert from a press.
- **Buttons on the other widgets (2026-12-20) — built, pressed from the
  shell on the test copy; NOT yet pressed as placed widgets.** Daniel, on
  hearing that Timer & Focus could only show a countdown started in the
  menu: "then whats the purpos of the widjet fix that and check others so
  its usefull". He confirmed the proposal before it was built.
  - **Timer & Focus** has buttons in every state. Nothing running: start
    buttons (small: 5, 15, 25 min and Focus 25 / 5; medium: the menu's six
    timer lengths on the left, its three focus rhythms on the right —
    `WidgetPresets`, checked against `TimerTool.presets` and
    `FocusPreset.all`). Timer running: Cancel. Focus running: Pause /
    Resume, Skip, Stop. Just ended: "Time's up" over the start buttons. In
    the medium size the timer has the left half and focus the right, each
    on its own; the old one-countdown-across layout is gone. The tools'
    entry points: `TimerTool.start(minutes:)` / `cancelTimer()`,
    `FocusTool.start(cycle:)` / `setPaused(_:)` / `skipPhase()` /
    `stopSession()`. Pause and resume are separate commands, not a flip, so
    a press that arrives twice does one thing.
  - **System** has a refresh button in its corner. A press always gets a
    widget a new picture, outside the reload budget, so this is how to get
    a glance between the quarter-hourly looks: `RefreshSystemIntent`
    measures the CPU over one second, the picture that follows shows it
    ("CPU now", `SystemWidgetMath.liveFor` = 20 s), and the next routine
    look is an average again. All inside the extension; the app need not
    run.
  - **AI Usage** has the same button: the app reads every linked account
    again (`AIUsageTool.refreshForWidget`, back after 5 s at most; an
    answer that comes later still reaches the widget at once for a
    minute, `widgetAsked`). With `MAXCANDELA_WIDGET_SAMPLE` the sample is
    renewed instead, so the press visibly does something on a test copy.
  - Each of these writes its widget's file **before** the board answers
    (`perform` in `WidgetSwitchBoard.install`): the answer is what lets
    the widget be drawn again. A click that is not on a button still opens
    the menu. `CornerButton` is drawn over the widget's top right corner;
    the header keeps clear of it (`WidgetHeader(reserve:)`).
  - **Verified from the shell on the test copy:** timer start and cancel;
    focus start, pause (twice: once), resume, skip to break, stop, each
    read back from timer.json with the press answered; a 999-minute start
    refused; AI Usage's refresh rewrote the sample; with the app not
    running, a Timer press from the sandboxed stand-in started it and the
    timer was counting **2.4 s** after the press. 416 tests; every state
    read in the renderer's `buttons-dark.png`.
  - **Seen on the placed widgets** (window captures, 5:13 that morning):
    Timer & Focus small with its four start buttons; the refresh button
    on AI Usage (large, medium) and System (small, medium).
  - **Clicked by Daniel on placed Timer & Focus widgets (small and
    medium), 5:22:** start and cancel work. So a widget extension's own
    sandbox may post the notification, and the app answers (chronod:
    "Finished handling interaction. Elapsed: 0.07–0.17"). His report was
    the lag, fixed the same morning: see "A timeline is a handful of
    pictures". His nine clicks after the fix (5:45, log): from the click
    to the new picture, a start took 0.56–0.79 s and a cancel 0.30–0.43 s
    ("ok looks good").
  - **Not verified:** a Switches tile, System's refresh (it runs only in
    the extension) and AI Usage's refresh clicked on a placed widget; a
    click with the app not running; AI Usage's refresh against a real
    account. **The Accessibility API
    can't stand in for the click:** Notification Center lists a widget's
    button (AXButton "Refresh") with no actions, and AXPress on it returns
    success and runs nothing. Only a real click tests a placed widget.
- **Before it ships:** in no uploaded build. The source is 2.1.11 (31)
  since 2026-12-20 (`xcodegen generate` has been run; do it again on a
  fresh clone). The archive's automatic
  signing will create an App ID and profile for
  `com.maxcandela.MaxCandela.Widgets`: Daniel's step. App Review notes: the
  app group (shared only between the app and its own widgets) and the
  widgets. `/privacy`: say that figures shown in a widget are kept in a file
  on the Mac for it. (Both done 2026-12-20: see the 2.1.11 entry.) The English description
  (saved in App Store Connect) and the home page (`#widgets`,
  deployed the same day) have had widgets since 2026-12-20, and an eighth
  store screenshot shows them (in App Store Connect since that day).
  `/support` has a "How do I add the widgets?" entry since 2026-12-20
  (deployed); the six translated listings say nothing about widgets yet. `scripts/bundle-macos.sh`
  builds no extension, so a `dist/` app has no widgets (an ad hoc program
  that merely claims the group still launches — checked with a bare tool).

### Smoke test of the 2.1.9 source (2026-12-14)

Run on the sandboxed test copy (Xcode Debug build of the current tree,
re-signed with the shipping entitlements), M1 Pro 16″, macOS 26.6.2, with
the same tools as the 2.1.6 run below. `swift build -c release` also passes.
**Works:** the menu lists all 14 free tools, Extra Dim, Warmth and the 11
Pro rows, with Window Snapping hidden (sandboxed) · Keep Awake (the
assertion appears, Off removes it) · Timer (menu-bar countdown, Cancel) ·
Focus (countdown, Stop) · Clipboard UPPERCASE / Base64 (invalid JSON left
alone) · Generate UUID / ISO date · boost 1.8779 at 4.0× and back to 1.0000,
trigger window gone · Extra Dim 40% → 0.8392 · Warmth lowers G/B only ·
Search Tools ("dock" finds every Extra Dock row) · the menus of Breaks,
Scratchpad, Color Picker, World Clock, Calendar, Sound, System, AI Usage
(Claude Code row live), Desktop, Hide Menu Bar Icons, Screenshot,
Shortcuts, File Shelf, Dim Background Windows, App Volume · Extra Dock (see
its section). **Not run this time** (unchanged since the 2.1.6 run, or
behind a permission the test copy lacks): Bluetooth, Next Meeting, the
screen-capture tools, mic mute, Desktop's curtain, the dimmer overlay. All
seven store screenshots were re-shot afterwards.

### Smoke test of 2.1.6 — the live store build (2026-12-13)

Run on the store-installed 2.1.6 (26) (receipt present, Pro unlocked by a
lifetime purchase), M1 Pro 16″, macOS 26.6.2, sandboxed as shipped. **How:**
computer use cannot see MaxCandela (an accessory app it does not list), so the
menu was driven through the Accessibility API from the shell —
`scripts/smoke/mcax.swift` (press rows of the closed menu, read marks and
sliders, drive panels, capture windows with `screencapture -l`), and effects
were checked outside the app: `pbpaste`, `pmset -g assertions`, the gamma
table (`scripts/smoke/gamma.swift`), CoreAudio, CGWindowList, `defaults`.

**Works:** Keep Awake (assertion "MaxCandela Keep Awake", released by Off) ·
Timer (menu-bar countdown, "Time's up", clears itself) · Focus (countdown,
Stop) · Breaks (on/off) · all 15 clipboard transforms (invalid JSON leaves the
clipboard alone) · clipboard history + the Pro panel (newest first, live
update, search, Copy) with **no macOS pasteboard-privacy prompt on 26.6.2** ·
Scratchpad (type, Copy All, persists, Clear) · Color Picker (system loupe,
hex copied) · Generate (all five + QR from clipboard, decoded back exactly) ·
World Clock (cities add/remove) · Calendar (date in menu bar, week numbers) ·
Sound (**mic mute writes work sandboxed**, read back via CoreAudio) · System
(CPU/battery in the menu bar, matches `pmset`) · Desktop (wallpaper curtain
at desktop-icon level + notch band, both come down cleanly) · boost on/off
(1.8779 at 4.0×, back to 1.0000) · Extra Dim (40% → 0.8392 = 0.68^(1/2.2)) ·
Warmth (G/B only, combines with dim, neutral restores) · `maxcandela://`
on/toggle/off/unknown · ⌃⌥⌘B (needs real modifier events to test — a
synthetic key with flags alone is ignored by Carbon) · Launch at Login on/off
· Menu Layout grouped ↔ flat · Change Shortcut… dialog · Hide Menu Bar Icons
(divider + chevron; collapse stretches the divider to 5,002 pt) · Shortcuts
(Add a Shortcut… saves the name) · File Shelf panel opens · App Volume lists
playing processes live · the Screen Recording, Calendar and Bluetooth
prompts appear on first use (Calendar shows our usage string).

**Pro tools, after Daniel granted the permissions (2026-12-14):** Screenshot
(Capture Screen → editor at 3456 × 2234 with all seven markup tools, Copy puts
a PNG on the clipboard — but only after a relaunch: the grant does not reach
the running process) · Copy Text (a test card read back exactly, both lines;
the very first attempt copied nothing, cause not found, every later one
worked) · Scan QR Code (the card's URL exactly) · Next Meeting (reads the
calendar) · Bluetooth (lists paired devices; connecting not tried — it would
move Daniel's own devices) · App Volume (afplay set to 30%: the tap's IO
starts at once and stops when playback ends, no errors; loudness itself not
measured) · File Shelf (drop, Convert ▸ JPEG, save sheet — see the 2.4.5(i)
note) · Dim Background Windows (background brightness 65.7 → 44.3 at the 35%
setting, front window untouched; off removes the overlay).

**Still not run:** running a shortcut, connecting a Bluetooth device, Breaks'
reminder panel. Synthetic input quirks seen, probably not bugs: a 50 ms click
did not select a shelf tile (a held press did), and Return did not reach the
save sheet or an AX-opened menu (a click did).

**Found:** App Volume naming Chrome after its helper (fixed, above). One to
check by eye: with Hide Menu Bar Icons expanded, Accessibility reports the
chevron *left* of the divider (967 vs 1005 pt) though the code means it to sit
right; collapsed, it reads right of the divider as intended.

### DEBUG-only preview flags (macOS)

Compiled out of release builds, so they can never affect real users. Prefix the
run command, e.g. `MAXCANDELA_FORCE_TRIAL=3 swift run MaxCandela`. Kill any
running instance first (`pkill -x MaxCandela`) to avoid two menu-bar icons.

| Flag | Effect |
|---|---|
| `MAXCANDELA_FORCE_TRIAL=5\|4\|3\|2\|1 swift run MaxCandela` | Trial with N days left (countdown +   tooltip) |
| `MAXCANDELA_FORCE_TRIAL=expired swift run MaxCandela` (or `0`) | Trial ended → paywall on click |
| `MAXCANDELA_FORCE_TRIAL=trial\|licensed swift run MaxCandela` | Full trial / Pro-unlocked |
| `MAXCANDELA_FORCE_PAYWALL=1 swift run MaxCandela` | Skip the debug auto-unlock and run the **real** entitlement + trial-clock code (see below — this is not a way to force a paywall) |
| `MAXCANDELA_FORCE_WELCOME=1 swift run MaxCandela` | Re-show the first-run welcome popover |
| `MAXCANDELA_FORCE_THERMAL=nominal\|fair\|serious\|critical swift run MaxCandela` | Force an OS thermal state (eases/cuts the boost) |
| `MAXCANDELA_FORCE_TEMP=43.5 swift run MaxCandela` | Fake the chassis thermometer → walk the ease/protect ladder without cooking the Mac |
| `MAXCANDELA_FORCE_NO_HEADROOM=1 swift run MaxCandela` | Pretend no display has EDR headroom → preview the "no boost available" alert (what App Review saw on a MacBook Air) |
| `MAXCANDELA_OPEN_MENU=1 swift run MaxCandela` | Opens the menu by itself 2 s after launch, so its layout can be captured without a click |
| `MAXCANDELA_GOOGLE_CLIENT_ID=….apps.googleusercontent.com swift run MaxCandela` | Offer Gemini under AI Usage ▸ Link an Account in a debug run (a bare binary has no Info.plist to read `GoogleOAuthClientID` from) |
| `MAXCANDELA_WIDGET_DIR=/some/folder swift run MaxCandela` | Write the widgets' files (timer.json, world-clock.json, ai-usage.json, switches.json) into that folder, so what the app hands its widgets can be read without an Xcode build. Such a run also takes Switches presses, under a name of its own: `scripts/smoke/widget-press.swift` with `com.maxcandela.MaxCandela.dev.widget.press` (run 2026-12-20 under its first name, `….widget.switch`; the test copy's name does not reach it) |
| `MAXCANDELA_WIDGET_SAMPLE=1` | The AI Usage widget gets the gallery's sample accounts; the tool's own figures are kept out of it (`scripts/smoke/widget-test-copy.sh --launch` sets it) |
| `MAXCANDELA_FORCE_WIDGETS=1 swift run MaxCandela` | Say the build has widgets: shows "Add Desktop Widgets…" under Search Tools and the welcome's widgets sentence. A bare run has no widget extension, so without it both are absent. `scripts/make-app-screenshots.sh` sets it, so the menu captures match the App Store build |
| `MAXCANDELA_RC_API_KEY=appl_… swift run MaxCandela` | Turn RevenueCat on in a debug run. Off otherwise — dev launches must not count as customers, and a bare binary has no Info.plist to read the key from. SDK output goes to the unified log, not stderr: `log show --last 5m --predicate 'subsystem CONTAINS "revenuecat"'` |

**The offer-code sheet is NOT ours to position** (measured 2026-07-28, installed
1.1.3 build 14). `centerAttachedSheet` logged *nothing at all* across a 2-hour
window while the sheet was demonstrably presented — its strings are in the
shipped binary, so the code ran and found `anchor.attachedSheet == nil`. The
sheet is drawn by `StoreKitUIServiceMac` out of process, so there is no window
of ours to move and the sandbox offers no supported way to move another
process's window. Do not "fix" the centring by tweaking the maths — it never
gets a window. `hostedWindow(of:)` also checks `childWindows` in case some
StoreKit UI attaches that way, and a one-shot `redeem survey —` log line dumps
what windows existed; read that before touching this again. The **payment**
sheet is different — `purchase(confirmIn:)` takes an NSWindow explicitly and
plausibly is a real sheet, so centring may work there. Unverified.

**"Redeem Code…" cannot be tested under `swift run`** (verified 2026-07-28 from
`log show`). `AppStore.presentOfferCodeRedeemSheet` throws `ASDErrorDomain 507
"No client to present code redemption sheet"` — a bare SwiftPM binary is not an
App Store-installed bundle, so StoreKit has no client to host the sheet. The
`catch` then opens `apps.apple.com/redeem` in the browser, which looks like the
app "going to the gift-card page" but is just the documented fallback. The
store-installed build presents it correctly, in-process, via
`StoreKitUIServiceMac` (`…/redeem/?pbid=com.maxcandela.MaxCandela&ctx=offercodes`).
Test redemption **only in the Mac App Store copy** — not `swift run`, not
`dist/MaxCandela.app`. Note that sheet is an `AMSUIWebView` in *another
process*, so `AppMenu`'s Edit menu may not reach it; ⌘V there is unverified.

Note: plain `swift run` (DEBUG) auto-unlocks (returns `.licensed`) so dev isn't
gated on the App Store — that's why the trial/paywall don't show without a flag.
The auto-unlock also reports `ownsLifetime`, so **"Redeem Code…" is hidden in a
plain `swift run`** (and under `FORCE_TRIAL=licensed`). That is the shipping
behaviour for a lifetime owner, not a broken menu — use `FORCE_TRIAL=trial` to
see the item.

#### `FORCE_TRIAL=expired` vs `FORCE_PAYWALL=1` — they are not the same

Easy to confuse, since both are "about the paywall". They exercise opposite
things (`StoreManager.currentState()`):

- **`MAXCANDELA_FORCE_TRIAL=expired`** returns `.expired` immediately
  (the `MAXCANDELA_FORCE_TRIAL` block at the top of `currentState()`).
  StoreKit is never consulted, the receipt is never
  read, the clock never runs. It fakes the *answer* — use it to test the
  paywall **UI**. Deterministic, so this is the one for **App Store IAP review
  screenshots**.
- **`MAXCANDELA_FORCE_PAYWALL=1`** forces no state at all. It only disables the
  debug auto-unlock, letting execution fall through to the **real production
  path**: `Transaction.currentEntitlements` → `AppTransaction.shared` →
  `trialDaysRemaining(firstLaunch:)`. Use it to verify the licensing **logic**.

Consequences worth remembering:

- `FORCE_PAYWALL=1` usually shows **no paywall**. Under `swift run` there's no
  App Store receipt, so it falls back to the `com.maxcandela.firstLaunchDate`
  UserDefaults stamp; if this Mac first ran the app under 14 days ago
  (`StoreManager.trialDays`) the real answer is `.trial`. That's correct behaviour, not a bug.
- **`FORCE_TRIAL` wins if both are set** — it returns before the `FORCE_PAYWALL`
  check is reached.
- Only `FORCE_PAYWALL=1` can catch a broken trial clock or receipt read; the
  forced states bypass that code entirely, so ship-check with it at least once.

CI is `.github/workflows/ci.yml` (added 2026-12-13): on pushes to `main`/`dev`
and pull requests touching `apps/**`, a macos-latest job runs `swift build` +
`swift test` and an ubuntu job runs `npm ci`, `tsc --noEmit`, `npm run lint` and
`npm run build`. Checks only — `deploy-web.yml` still does the publishing. Every
step was run locally before it was committed, and the workflow has since passed
on GitHub (first runs 2026-12-14, on `dev` and `main`). The repo is public, so
macOS minutes are free.

### App Store build (Xcode project via XcodeGen)

SwiftPM has no Archive flow, so the App Store build uses a generated Xcode
project. `apps/macos/project.yml` is the source of truth; the `.xcodeproj` is
gitignored and regenerated:

```bash
cd apps/macos
brew install xcodegen          # once
xcodegen generate              # → MaxCandela.xcodeproj
open MaxCandela.xcodeproj      # then Product → Archive → Distribute
```

The project reuses the same `Sources/MaxCandela` code, `Resources/Info.plist`,
`Resources/MaxCandela.entitlements` (seven keys: sandbox, network client,
calendars, Bluetooth, user-selected files read-write,
audio input, and since the widgets the app group), and an app-icon asset
catalog at `Resources/Assets.xcassets` (generated from `make-icon.swift`'s
PNGs). A post-build script injects `GA_API_SECRET` and `RC_PUBLIC_API_KEY`
from the repo-root `.env` before signing (same as the CLI bundler).
**The script lists the built Info.plist as an input
(`$(TARGET_BUILD_DIR)/$(INFOPLIST_PATH)`) — keep that line.** Without it
Xcode may run the script before it writes the plist: on 2026-12-20 the
first build after the version change did (log: script, then
`ProcessInfoPlistFile`), and the app came out with an empty `GAApiSecret`,
which means analytics silently off. Every archive up to 2.1.10 (30) has
the secret (22 characters; checked that day), so nothing shipped without
it. With the line in, the same case (Info.plist touched, the test copy
rebuilt) wrote the plist first and kept the secret, as did two archives.
After any archive, check it:
`/usr/libexec/PlistBuddy -c 'Print :GAApiSecret' <archive>/Products/Applications/MaxCandela.app/Contents/Info.plist | wc -c`
(23 with the newline). `Bundle.module` (icon load) is guarded
by `#if SWIFT_PACKAGE` so it compiles under both SwiftPM and Xcode.
Since 2026-12-19 `project.yml` has a second target, `MaxCandelaWidgets`
(`type: app-extension`, embedded in the app's `PlugIns`; its own
`Resources/Widgets-Info.plist` and `Resources/MaxCandelaWidgets.entitlements`:
sandbox + app group). SwiftPM can't build an app extension, so the widgets
exist only in Xcode builds.

The CLI path (`scripts/bundle-macos.sh --pkg`) still exists as an alternative.

### Submitting to the App Store (Xcode Archive — like iOS)

Full walkthrough, since SwiftPM has no Archive button and this is easy to forget.

**Prerequisites**
- Signed into the Apple ID in Xcode → Settings → Accounts (team YU66583SCF).
- App Store Connect app record exists (bundle `com.maxcandela.MaxCandela`).

**Open the project**
```bash
open /Users/daniel/Codes/maxcandela/apps/macos/MaxCandela.xcodeproj
# regenerate first if project.yml changed:  cd apps/macos && xcodegen generate
```

**One-time signing setup (in Xcode)**
1. Select the **MaxCandela** target → **Signing & Capabilities**.
2. Check **Automatically manage signing** → pick the **Team**. Xcode
   auto-creates the Apple Distribution cert + App Store provisioning profile —
   no manual cert/profile downloads (the big win over the CLI path).
3. **App Sandbox** already shows (from the entitlements file) — leave as-is.

**Archive & upload (same as iOS)**
4. Set the run destination to **Any Mac** (not a specific device).
5. **Product → Archive**, wait for the build.
6. Organizer opens → **Distribute App** → **App Store Connect** → **Upload** →
   click through defaults → **Upload**.
7. Xcode signs with the distribution profile and uploads.

**After upload (App Store Connect)**
8. Build appears under the app after a few minutes of processing.
9. Finish: both IAP products, screenshots (product + IAP review), App Privacy
   label ("Usage Data → Analytics, not linked to identity"), attach the build
   to the version → **Submit for Review**.

The CLI `.pkg` + Transporter path is the fallback if Xcode signing ever fails.

### Verifying a brightness change actually works

Unit tests can't observe backlight. To verify boost behavior you must run the
app on real EDR-capable hardware and watch the display. When testing EDR output,
log `NSScreen.maximumExtendedDynamicRangeColorComponentValue` before/after and
confirm the clamp holds. A perceptual check (does the screen visibly brighten,
does disabling instantly restore it) is required before claiming it works.

## Conventions

- Shipping deployment target is **macOS 15.6** (Info.plist + project.yml). The
  SwiftPM `Package.swift` stays at macOS 14 for dev (`.v15` would force Swift 6
  tools / strict concurrency). The code uses no APIs newer than 14
  (`NSView.displayLink`) without an `#available` guard (process taps 14.2,
  the offer-code sheet 15.0, `purchase(confirmIn:)` 15.2); raising the target higher buys nothing but loses users
  — flagged to Daniel.
- Swift 5.9. Prefer public frameworks (AppKit,
  Metal, QuartzCore, CoreGraphics). Flag any private API in this file first.
- AppKit, not SwiftUI, for the menu-bar surface (finer control over
  status-item/overlay window behavior). Overlay windows are `NSWindow`, not
  SwiftUI scenes.
- Activation policy is `.accessory` (menu-bar only, no Dock icon).
- Match the existing file structure and comment density. One responsibility per
  file. Keep the kill-switch invariant intact in any change to the overlay path.
- No force-unwraps on `MTLCreateSystemDefaultDevice()` in shipping paths — a Mac
  can lack a usable Metal device; degrade gracefully.

## Current status / TODO

- [ ] **2.1.12 (32)** — source version since 2026-12-20 (Daniel: "so fix
      all and bive me the new build we can just change it"), to replace
      2.1.11 (31) while that waits for review. Over 31: the "Add Desktop
      Widgets…" row and welcome sentence, the two smoke-test fixes below,
      and the small World Clock widget's "yesterday" (it was cut to
      "yester…"). Archive: `build/MaxCandela-2.1.12-32.xcarchive`. All menu
      pictures were re-made that day: store shots 1 to 6, the hero capture
      (278×1069, `.menu-shot` margin −506 px; the older 1,018 pt capture was
      cut off at Legal by macOS's scroll arrow) and og.png. The site says the
      new tools "arrive in 2.1.12"; **deployed that day** (merge `8d3b365`,
      checked live). App Store Connect: Daniel took 31 out of review and
      renamed the record V2.1.12+32; What's New and the eight screenshots
      are the new ones. Build 32 (uploaded by Daniel, 3:32 PM) is
      attached. **Submitted for review
      2026-12-20 at 3:56 PM** (Daniel: "fix all"; "Waiting for Review", read
      back after a reload), as four items: the version, plus new texts for
      the purchases, which still described a brightness app: Lifetime
      "Unlock every Pro and display tool. Pay once.", Monthly "Every Pro and
      display tool. Cancel anytime.", and the subscription group's display
      name "MaxCandela Pro" (was "Full display brightness"). The old texts
      still show "Approved" beside the new ones (see also
      `docs/app-store-listing.md`).
- [ ] **Two bugs from the smoke test of 2026-12-20, fixed in the source,
      NOT in build 31; go out with 2.1.12 (32).** (1) The boost's "off" from
      a widget or a `maxcandela://` link ran 0.6 to 12 s late in about a
      third of tries: the render loop starved the main queue (see the 30 Hz
      gotcha). Any main-queue work was held up while the boost was on, so
      older builds with this loop have it too. After the fix: 0 late of 11
      links and 16 widget presses; lift and headroom constant over a 35 s
      hold. (2) Pressing the ☀️ through Accessibility did nothing
      (`NSApp.currentEvent` is nil then); it now opens the menu, in toggle
      mode too. Measured on the sandboxed debug copy. Not run: VoiceOver
      itself, a Release build, the boost judged by eye at 30 Hz.
- [ ] **The app says its widgets exist (2026-12-20) — in the source, NOT
      in build 31; goes out with the next build, 2.1.12 (32).** Daniel
      asked whether the tutorial was still good; it was accurate, but
      nothing in the app mentioned widgets, and a widget is added from the
      desktop, so the menu never shows them ("fix all"). Now, in a build
      that has the extension (`WidgetHelp.isAvailable`): a row **"Add
      Desktop Widgets…"** right under Search Tools in both layouts, which
      opens a dialog with the widgets and Apple's steps (Control-click the
      wallpaper ▸ Edit Widgets; Notification Center; Remove Widget — Mac
      User Guide, read that day), and one sentence in the first-run welcome
      pointing at the row. People who update never see the welcome again
      and there is no what's-new notice, so the row is what reaches them.
      **Seen on the debug build** (`MAXCANDELA_FORCE_WIDGETS=1`, windows
      captured by id): both welcome versions, the row under Search Tools,
      the dialog. 418 tests; an Xcode Debug build compiles. Not run: a
      signed build with the real extension.
      **Before 2.1.12 is archived:** bump the version (the source still
      says 2.1.11 (31), and is now ahead of that build); re-make every menu
      capture, because the flat menu is one row taller (1,018 → 1,040 pt
      sandboxed): `make-app-screenshots.sh` (it sets the flag), then
      `optimize-web-images.sh`, `MenuMock`'s height and `.menu-shot`'s
      margin (−455 → −477 px), and og.png. Until then the store shots and
      the site show build 31's menu, which is right for what is in review.
      The support page's widgets entry does not mention the row, for the
      same reason.
- [ ] **Desktop widgets (2026-12-19) — in 2.1.11 (31), submitted for review
      2026-12-20 (see that entry); the "not committed, in no build" below
      is the state they were written in.**
      AI Usage, Timer & Focus, World Clock and System as WidgetKit widgets;
      one new entitlement (app group). Placed from the test copy and seen
      2026-12-20; the layouts were redone that day to fill their frames.
      Details and the seen / not verified lists under "Widgets". Next:
      Daniel's verdict on the new layouts, the open checks (a click, a
      placed Timer widget); then site, `/privacy`, listing, review notes,
      and a 2.1.11 (31). **Switches, a fifth widget with tiles that turn
      tools on and off, was added 2026-12-20**, and an icons-only version
      of it as a sixth: both work from the shell on the test copy, neither
      has been pressed as a placed widget ("The Switches widget"). The
      same day Timer & Focus got start / cancel / pause / skip / stop
      buttons, and System and AI Usage a refresh button ("Buttons on the
      other widgets"): Daniel clicked Timer & Focus on placed widgets
      (works; the 5 s lag he reported is fixed), the rest were pressed
      from the shell only.
      Review notes must then also say that a widget's tile switches tools
      in the app and starts the app, without a window, when it isn't
      running. The test copy was removed 2026-12-20 (see "Widgets").
- [ ] **Claude plan limits in AI Usage (2026-12-19) — in 2.1.11 (31),
      submitted for review 2026-12-20; still never clicked in a sandboxed
      build.** The 5-hour and weekly percentages of a Claude plan, read
      from Claude Code's status line, turned on with one click (Daniel's
      call the same day); details, what was and wasn't verified, and the
      before-it-ships list are under "AI Usage" ▸ "Claude plan limits".
      Open: click Turn On in a sandboxed copy (screen unlocked); install the
      status line on a real Claude Code and compare the menu with `/usage`;
      then the site, `/privacy` and listing text, the App Review notes, and
      a 2.1.11 (31).
- [ ] **Comparison pages rewritten to sell MaxCandela (2026-12-19) —
      committed and pushed to `main` 2026-12-20 (Daniel: "ok now deploy");
      Request Indexing on the three pages is still to do.** Daniel, about `/betterdisplay-alternative/`:
      "a bad comparation … we need my website to be better not promoting the
      competers". All three pages had a "Choose <competitor> if…" list, a
      link to the competitor's site and a "Try both" ending; the BrightIntosh
      page opened with "the cheapest way to get the boost". Now each has an
      h1 that states the gain (the `<title>` carries "<X> alternative for XDR
      brightness — MaxCandela"), a "Why pick MaxCandela over X" list, a table
      whose MaxCandela column reads first (`.ours` in `globals.css`), the App
      Store badge top and bottom, and **no URL of a competitor anywhere on
      the site**, visible or hidden (`comparisonSchema` now takes the other
      app's name only; its `mentions.url` is gone — Daniel, same day: "delete
      all the url that moves users out"). The links that still leave the
      site are the App Store, Apple's pages cited as sources in the guides,
      one Digital Trends citation on `/how-it-works/`, and the Apple / Google
      / RevenueCat links on `/privacy`, `/terms` and `/support`. **The rule, repeated in each
      file's header comment:** a fact about the other app appears only where
      it is compared with ours, and it still has to be true. So the prices
      we lose on stay in the tables (BrightIntosh $1.99; Vivid €10 on its own
      site, which is why that page says "less *in the Mac App Store*"), and
      one section per page, "Does MaxCandela replace X?", says what
      MaxCandela does not do plus the PROLED / M5 Pro·Max caveat. Every
      competitor fact was re-read from its source that day (only change:
      BrightIntosh 6.0.14). The pages also still said "26 tools"; they now
      say 28 other / 29, as the home page does. `/how-it-works/`'s "Which
      apps" table: last column is "What you get", Setapp and "sold direct"
      for Vivid dropped. tsc, lint and `npm run build` pass; seen in Chrome
      at desktop width and at 390 px (iframe). After it deploys: Request
      Indexing on the three pages.
- [x] **Rating request widened to tool users (2026-12-13; was the growth
      TODO of 2026-12-04).** `ReviewPrompt` kept its boost route and gained a
      tool route: any row chosen in the status menu (`NSMenu.didSendAction
      Notification`, which Search Tools also posts; Quit excluded) on ≥ 5
      distinct local days over ≥ 7 days, in **any** licence state — free
      users included — but never within 3 days of a paywall
      (`paywallWasShown()` in `showPaywallAlert`). The delayed ask re-checks
      the paywall before firing, because "Turn Boost On" on an expired trial
      shows its paywall only after an async licence check. One ask per
      version across both routes; never on a `KnownIssues` chip. Unit-tested;
      ships in 2.1.7. Global-hotkey panel opens don't count — menu use only.
- [ ] **AdSense: re-apply later (Daniel, 2026-12-14: "wait a bit").** The
      loader is paused (`ADSENSE_ENABLED = false` in `lib/consent.ts`) since
      the "Low value content" rejection of 2026-10-20. Wait until the
      2026-12-14 guides are indexed and earning impressions in Search
      Console, then: AdSense → Sites → maxcandela.com → Request review.
      If approved: flip `ADSENSE_ENABLED` to true, rewrite the AdSense
      bullet in `/privacy` (it says no ad code loads), and add Google's
      certified consent message (AdSense → Privacy & messaging) for the
      EEA/UK — the site's own consent bar is not a certified CMP.
- [ ] **RevenueCat rejected the store receipt — fixed in 2.1.7, which never
      shipped; the fix reaches users in 2.1.9 — verify after that release.** The live 2.1.6 logged "There was an unknown backend error.
      Rejecting receipt. (7934)" 39 times in a day on the dev Mac (a
      Lifetime purchase), and RevenueCat holds no purchase for any of its 12
      customers. **Cause:** 7934 is `oldReplayedReceipt` (named in SDK
      5.100.0+; 5.87.1 didn't know it, hence "unknown"). The SDK's StoreKit 2
      observer re-posts an old transaction on every app activation, and the
      backend refuses rapid replays; RevenueCat's fix (purchases-ios #8142,
      released 5.100.0) adds a 5-minute cooldown per transaction. **Fix:**
      SDK `from: 5.109.0` (2026-12-14). The keys were never the problem —
      the In-App Purchase key and App Store Connect API key both show "Valid
      credentials", and the RevenueCat app's bundle ID matches. Also fixed
      the same day, dashboard-side: the "Error fetching offerings" every 30
      min was an empty Offerings list; a `default` offering now holds the
      Lifetime and Monthly packages. **After 2.1.9 is installed from the
      store:** `log show --last 1h --predicate 'process == "MaxCandela" AND
      eventMessage CONTAINS "7934"'` should go quiet, and the dev Mac's
      customer (`46E8…`) should show the Lifetime purchase. Optional, more
      robust: App Store Server Notifications → RevenueCat (reveal the URL
      under the app's settings in RevenueCat, paste it into App Store
      Connect → App Information → Production Server URL, then switch on
      "Track new purchases from server-to-server notifications").
- [ ] **Launch on Product Hunt (2026-12-13, Daniel: add to TODO).** "27 Mac
      tools, 14 free, one menu-bar icon" — the Product Hunt tools are
      connected, so Claude can draft the tagline, description, first comment
      and gallery (the six store screenshots) and suggest a launch day.
      Daniel submits. Best after 2.1.7 is live and the Pro tools that are
      still unrun have passed.
- [ ] **Reviewer copies are offer codes now (2026-12-04).** Apple ended promo
      codes for In-App Purchases on 2026-03-26 (developer.apple.com/news/?id=gf6mgrs6);
      offer codes cover every purchase type. App Store Connect → In-App
      Purchases → MaxCandela Pro Lifetime → Offer Codes → one-time-use codes
      (expiry at most 6 months), redeemed by their URL or in the App Store.
      Redeem one before sending any.
- [x] Project scaffold: SwiftPM manifest, docs, source skeleton, tests.
- [x] Monorepo layout: `apps/macos` + `apps/web` + `scripts/`.
- [x] Menu-bar icon opens the menu (toggle, status, purchases, Legal, Quit).
- [x] Web app: Next.js static export, nav-bar toggle, HDR video assets
      (`scripts/generate-hdr-video.sh`), `dynamic-range` detection.
- [x] Web boost verified on hardware (fullscreen multiply-blend; verified with
      3 nit levels at the time — the selector was since removed; the code now
      picks the 1600-nit PQ clip, or the HLG clip where HEVC is unavailable).
- [x] Native trigger + gamma lift implemented; live 1 s headroom poll/clamp.
- [x] Native gamma lift verified on hardware — table path with >1.0 values
      works. Color washout fixed via encoded-gain math + calibration-preserving
      tables (see boost mechanism section).
- [x] Color fidelity verified on hardware after the encoded-gain fix (in daily
      use since, no washout).
- [x] StoreKit 2 paywall: 5-day trial, $9.99 lifetime / $0.99 monthly IAP,
      restore purchases, transaction listener; off/quit never gated. Paywall +
      first-run welcome dialogs use the brand logo (bundled `AppIcon.png`
      resource). Debug: `MAXCANDELA_FORCE_TRIAL`, `MAXCANDELA_FORCE_WELCOME`.
- [x] First-run onboarding: welcome popover anchored to the ☀️ status item
      ("MaxCandela lives up here") so users find the menu-bar-only app.
- [x] Brand mark everywhere, from **one source of truth**:
      `assets/brand/MaxCandela_Logo.png` (transparent MacBook + starburst,
      1254², supplied artwork). `scripts/make-icon.swift <out.iconset> --all`
      resamples it into the macOS iconset, `Assets.xcassets`, the SPM
      `Resources/AppIcon.png` (dialogs), and the web icons;
      `scripts/make-hero.swift apps/web/public` renders `og.png`.
      **Both scripts used to *draw* the mark procedurally** — replacing the
      PNG alone would have been silently overwritten on the next
      `bundle-macos.sh` run, so they now read the source file instead.
      macOS icons get a dark rounded tile (`tile: true`): the artwork's laptop
      is near-black, so on transparency it disappears against dark wallpapers
      in the Dock at 16–32 px. Web assets stay transparent.
- [x] Packaging: Info.plist, sandbox entitlements, generated icon,
      `bundle-macos.sh` (.app verified locally with ad-hoc signing; --pkg for
      App Store).
- [x] Web: marketing page (hero, live demo, features, pricing, FAQ) + UX
      polish (anchor scroll-margin, ScrollLink so nav/CTAs don't pollute the
      back stack, thermal-dim explanation copy).
- [x] Verify gamma/EDR APIs work inside the **sandboxed** build — confirmed via
      the codesigned `dist/MaxCandela.app` (boost + thermal work sandboxed).

### App Store submission — DONE (Daniel drives, Apple-side)

> **Status check 2026-07-28:** MaxCandela is **live on the Mac App Store**
> (`id6792267034`), 1.0.9 published 2026-07-27, confirmed present in the US, KR
> and GB storefronts via the iTunes lookup API. The web CTAs point at the real
> store URL (`APP_STORE_URL` in `apps/web/lib/site.ts` → hero badge + both
> pricing cards); the remaining ScrollLinks are section jumps, which is correct.
> Nothing in this section is outstanding — it is kept as the record of what the
> first submission required. New versions only need the Archive → Distribute
> steps in "Submitting to the App Store" above.

- [x] Xcode project generated (XcodeGen, `apps/macos/project.yml`) — builds &
      archives for the App Store; icon asset catalog, entitlements, GA-secret
      injection all wired. Full Archive steps in the "Submitting to the App
      Store" section above.
- [x] App Store Connect setup — COMPLETE: app record (bundle
      `com.maxcandela.MaxCandela`, SKU `maxcandela-macos-001`), keywords,
      content-rights/age (4+), and everything below:
  - [x] Finish both IAP products: `com.maxcandela.pro.lifetime` ($9.99
        non-consumable) + `com.maxcandela.pro.monthly` ($0.99/mo subscription
        in a "MaxCandela Pro" group) — product IDs must match the code exactly.
  - [x] Set the App Privacy label: **"Usage Data → Analytics, not linked to
        identity"** (NOT "data not collected" — the app sends anonymous GA4).
        Note: adding AdSense to the *website* doesn't change the *app's* label.
  - [x] **Create + upload screenshots**: App Store product screenshots (Mac
        sizes, e.g. 2880×1800) showing the menu-bar toggle + brightness effect,
        AND an IAP review screenshot (the paywall / purchase menu) per product.
  - [x] **Archive & upload**: Xcode → Product → Archive → Distribute App →
        App Store Connect (auto-signing creates the cert + profile — no manual
        certs/`.pkg` needed). CLI `.pkg` + Transporter is the fallback.
  - [x] **Submit for App Review.**

### Analytics / ads

- [x] Google Analytics configured & LIVE. Web Measurement ID `G-2E5J2Q7FC8` in
      `apps/web/lib/analytics.ts`; app uses the same ID (baked into
      `Resources/Info.plist`) + API secret injected from the gitignored `.env`
      (Xcode build-phase and the CLI bundler). App events: app_launch,
      boost_enabled/boost_disabled, paywall_shown, purchase_completed; web:
      page views + boost toggle. DEBUG never sends. `/privacy` discloses it.
- [x] RevenueCat conversion tracking (2026-09-03) — code complete, builds,
      55 tests pass, **console side done the same day**: project `MaxCandela`
      (id `eef621b0`), app "MaxCandela (App Store)", entitlement `pro` with
      both products attached. The In-App Purchase key and App Store Connect
      API key are the ones the Geesly app already used — verified in App
      Store Connect that the IAP key sits under this team, and the product
      import returned exactly `com.maxcandela.pro.*`, which proves the ASC key
      reaches the right team too. Public SDK key is **in
      `Resources/Info.plist`** (`RCPublicAPIKey`, committed — public by
      design) and mirrored in `.env`. **Goes live with the next App Store
      build**; nothing reports until then. Details under "Conversion
      tracking (RevenueCat)" above.
- [x] Google AdSense **removed** (2026-08-27). The loader
      (`ca-pub-7400069037778721`) shipped on all five pages for months, pulled
      ~200 KB of JS, set ad cookies, and served **zero ads** — AdSense never
      approved the site and no ad units were ever placed. It was pure page-speed
      and consent cost for no revenue, so `layout.tsx` no longer loads it and
      `/privacy` now states the site carries no advertising. Re-add both
      together if AdSense is ever revisited; note it also cannot serve on a
      non-HTTPS page, which this site still is (see "Enforce HTTPS" below).
      **Re-added 2026-10-07** at Daniel's request — same loader, same native
      `<script>` in `layout.tsx` (not `next/script`: AdSense rejects its
      `data-nscript` attribute), and `/privacy` restored to the AdSense
      disclosure. No ad units are placed; the loader alone serves only Auto
      ads, and only once AdSense approves the site.
      **Paused 2026-12-14** (`ADSENSE_ENABLED = false` in `lib/consent.ts`)
      after the "Low value content" rejection — see "Cookie consent".
- [x] App menu polish: trial countdown (`Free trial — N days left`) + hover
      tooltip on the ☀️; menu now shows the *real live* headroom instead of the
      inflated theoretical max; brand logo in the paywall + welcome dialogs.
- [x] Web legal pages: /privacy, /terms (incl. subscription disclosures),
      /support, /about — shared footer links from every page. App Store
      Connect requires the Privacy Policy + Support URLs, so the site must be
      **deployed** before submission (any static host; out/ is the artifact).
- [x] Web: site-wide instant boost (BoostProvider in root layout, priming,
      next/link navigation, sessionStorage restore); glow-free CSS.
- [x] Thermal-aware protection: `ThermalMonitor` eases the boost as the Mac
      warms and — at critical — actively **dims below native** (`criticalDim`
      0.8) to shed heat; fan control documented as impossible in-sandbox.
- [x] **Thermal protection actually reachable (2026-07-27).** Users reported a
      hot screen with no protection, and they were right: it hung off
      `ProcessInfo.thermalState`, which never leaves `.nominal` for display
      heat, and the ceiling reached only the gamma lift, never the EDR trigger —
      so even at critical the panel stayed in HDR mode and just *looked*
      dimmer. Now a three-axis guard (panel-exposure model, chassis
      thermometer, OS state) drives a proportional ceiling and drops EDR when
      cut. Also fixed: the thermal notification ran `refreshTargets()` off the
      main thread. Hardware-verified; see "Thermal handling".
      Versioned as **1.0.9 (9)** — LIVE on the Mac App Store since 2026-07-27.
- [x] SEO: domain maxcandela.com wired (`lib/site.ts`), canonical + OG/Twitter
      tags + `og.png`, `sitemap.xml` + `robots.txt`, JSON-LD SoftwareApplication
      structured data (with prices, no fake ratings), per-page meta descriptions.
- [x] **SEO audit + repair pass (2026-08-27).** The headline bug: the root
      layout set `alternates.canonical = SITE_URL` and **no child page
      overrode it**, so `/about/`, `/privacy/`, `/terms/` and `/support/` each
      shipped `<link rel="canonical" href="https://maxcandela.com/">` — telling
      Google all four were duplicates of the home page while the sitemap asked
      for them to be indexed. Same root cause hit OG: children set `title` but
      never `openGraph.title`, so every page's `og:title`/`og:url` was the home
      page's. Next merges page metadata over the layout's **shallowly** — a
      page that omits `alternates`/`openGraph` inherits them whole. Fixed with
      `lib/metadata.ts` → `pageMetadata({path, title, description})`; use it for
      every new page rather than hand-writing a metadata object, or the bug
      comes straight back. Also landed: `robots` meta with
      `max-image-preview:large`; `og:locale`; `themeColor` (on the `viewport`
      export — it is silently ignored in `metadata`); JSON-LD split so
      `SoftwareApplication` + `FAQPage` describe the home page and only
      `Organization` + `WebSite` are site-wide (the app node was being emitted
      on `/privacy/` and `/terms/`, which claimed each legal page *was* the
      app); offers relabelled `category: 'In-app purchase'` because the store
      listing is Free and a bare $9.99 Offer contradicted it; `downloadUrl`/
      `sameAs` now link the site to the store listing; "MacBook Pro" added to
      the home `<h1>` and "XDR" to the title; in-body links from the home FAQ to
      `/support/` and `/about/`; `LegalShell` nav no longer a dead end.
      **No `aggregateRating`, deliberately** — the listing has 0 ratings and
      Google's policy forbids aggregating another site's, so the Software App
      rich result is unreachable and the block is entity data only.
- [x] **Home page was 10.45 MB of images (2026-08-27).**
      `public/compare-normal.jpg` and `compare-boosted.jpg` are 3456×2234 and
      ~5 MB each — and despite the `.jpg` extension they are **PNGs** (`file`
      them). Both were `rel=preload`ed into a box CSS caps at 1240px, i.e. ~98%
      of the page weight and ~86% of every pixel discarded. Next's `<Image>`
      optimizer is unavailable under `output: 'export'`, so
      `scripts/optimize-web-images.sh` (needs `cwebp`) generates 1240/2480-wide
      WebP variants — **10.45 MB → 262 KB** on a 2× display, 105 KB on 1× — and
      `BeforeAfter` now takes `srcset`/`sizes` plus required `width`/`height`
      (without intrinsic dimensions the slider collapsed to zero height until
      the bytes landed — a CLS failure). Re-run the script after replacing
      either screenshot. *(2026-10-01: the two originals moved out of
      `public/` to `assets/screenshots/compare-{normal,boosted}.png` — renamed
      to match what they actually are. They are the regeneration **sources**,
      so they are kept, but anything under `public/` publishes verbatim, and
      leaving 10.45 MB of unlinked masters on maxcandela.com was the whole
      problem. `optimize-web-images.sh` reads the new path.)*
- [x] Sitemap `lastmod` is derived from git (2026-08-27). It was hardcoded
      `2026-07-21` on all five routes while four had been edited later, and a
      lastmod contradicting the `Last-Modified` header gets the signal
      discarded site-wide, not merely ignored. `app/sitemap.ts` now runs
      `git log -1 --format=%cI -- <source>` per route, so `deploy-web.yml`
      needs `fetch-depth: 0`. Do **not** replace this with `new Date()` —
      build time makes all five routes claim they changed on every deploy,
      which is the same falsifiable pattern and never self-corrects.
      `changeFrequency`/`priority` dropped: Google states outright it ignores
      both, and the old comment implied they did something.
- [x] IndexNow submits only what changed (2026-08-27) and reads the sitemap
      from the **built artifact**, not the live URL — Pages serves through a
      CDN, so a post-deploy fetch could return a cached sitemap missing a new
      route. A change to one page's source submits that route; anything shared
      (layout, components, CSS, public assets) submits all five. Note the
      changed-file test counts lines instead of using `grep -qv`: that exit
      status is **not** consistent across grep implementations (Daniel's local
      grep is ugrep, CI is GNU grep) and getting it backwards silently mails
      the wrong URL list.
- [x] Web deployment: LIVE at https://maxcandela.com via GitHub Pages +
      Actions (`.github/workflows/deploy-web.yml`), custom domain + HTTPS.
      Pushes to `main` touching `apps/web/**` auto-rebuild/redeploy.
      *(2026-07-21: workflow moved off EOL Node 20 → Node 24 LTS; `checkout@v7`
      + `setup-node@v6` for the node24 runner runtime — Node 20 is removed from
      GitHub runners 2026-09-16. `@types/node` bumped ^22 → ^24 to match.
      Pages actions stay at v3/v4 — no newer majors exist yet. Same day:
      **Next 15.5 → 16.2.10** + React 19.2.7 — tsc + static export verified.
      **TypeScript 7 was tried and REVERTED to 5.9.3**: TS 7's own `tsc
      --noEmit` passes, but `next build` crashes in Next's TS integration
      ("The id argument must be of type string") — retry when Next supports
      TS 7.)*
- [x] Update / refresh the website UI — visual design pass on the current dark
      theme (hero, sections, spacing, imagery) to make it feel more polished.
- [x] After the next deploy, verify ownership in **Google Search Console** and
      submit `https://maxcandela.com/sitemap.xml` (this is what gets indexed).
- [x] **Trial enforcement (2026-07-27) — was a total paywall bypass.**
      `BrightnessController.init` restored the persisted boost with **no
      entitlement check**, so anyone who simply left the boost on kept full
      brightness forever; the menu said "Trial ended" while the boost ran.
      Verified by forcing `.expired` with the boost persisted on: gamma table
      read 1.8779 (a live 4.0× boost). Fixed by splitting the restore out of
      `init` into `restorePersistedBoostIfWanted()`, called from
      `MenuBarController.enforceLicense()` *after* `currentState()` resolves;
      expiry mid-session calls `suspendForLicense()` (stops boosting but keeps
      the user's saved preference, so buying restores their setting) and shows
      the paywall once per launch. `isEnabled` now means *actually running*,
      distinct from the persisted `wantsPersistedBoost`. Re-verified on
      hardware: expired → 1.0000 and zero boost events; 3-day trial → 1.8779.
      Enforcement also runs on a 30-min timer + `didWakeNotification`, not only
      at launch/menu-open — otherwise a Mac left running across the expiry
      moment kept boosting. Versioned as **1.0.9 (9)** — LIVE on the Mac App
      Store since 2026-07-27.
- [x] **Trial starts at download, not first open — SETTLED 2026-07-28, do not
      re-open.** `AppTransaction.originalPurchaseDate` anchors the trial clock
      (5 days then, 14 since 2026-11-22 — the anchor is settled, the length is not),
      so someone who downloads today and opens in a week gets a short trial,
      and at 6+ days none at all — their first click is the paywall. That is
      the accepted cost of a tamper-proof anchor, chosen over fairness on
      purpose: a locally-stored first-launch date is resettable for unlimited
      free trials, and no unforgeable "first open" exists without a server
      (there is no backend — the site is a static export). Keychain storage is
      *not* the fix: it adds friction, but the user can still delete the item.
      Disclosed in both places, verified 2026-07-28 — `/terms` ("measured from
      the date your Apple Account first downloads MaxCandela") and the home FAQ
      ("open it soon after installing to get the full 14 days"); keep that
      copy accurate if the clock ever changes.
      The one idea worth costing if it is ever reconsidered: start at first
      launch but hard-expire at `originalPurchaseDate + N days`, which bounds
      the abuse instead of eliminating it, with no server. Not built.
- [x] Trial clock hardening: uses the App Store receipt's original purchase
      date (`AppTransaction.shared`) as the trial start, tamper-proof, with a
      UserDefaults first-launch fallback for dev builds.
- [x] Graceful behavior on non-EDR displays: clicking the icon on a display
      with no EDR headroom shows a "no boost available" explanation instead of
      flipping to a do-nothing on-state. Copy lives in `SupportMessages` and is
      model-specific — **never write "M1 or newer"**, an M1/M3 MacBook Air has
      no XDR panel and never boosts (this exact confusion cost the 1.0.4
      review). `SupportMessagesTests` fails the build on a bare "M1" claim.
- [x] Guideline 3.1.2 compliance (2026-07-20, after the 2.1 info-request
      rejection): paywall alert now spells out title/length/price + auto-renewal
      terms with clickable Terms of Use / Privacy Policy links (NSTextView
      accessory); right-click menu gained Terms of Use + Privacy Policy items
      and a renewal tooltip on Subscribe. Reply draft for the rejection lives
      in `docs/app-review-reply.md` (superseded by the 1.0.4 reply in the same file).
- [x] 1.0.4 rejection (2026-07-20, 5 issues) — app-side fixes DONE, shipping as
      **1.0.7 (7)**: Quit + Restore Purchases are reachable without knowing to
      right-click (Guideline 4 / 3.1.1) — double-click opens the menu, and on a
      no-headroom display (the reviewer's MacBook Air) a *single* click does,
      so that path can't dead-end again. Restore stays visible in every license
      state. A "Get Support" link was added under Legal.
      REMAINING, all App Store Connect metadata:
      attach + submit both IAPs with review screenshots (2.1(b)), state the
      trial/pricing in the App Description (2.3.2), and add the standard Apple
      EULA link to the description (3.1.2(c)). Checklist + reply text in
      `docs/app-review-reply.md`.
- [x] Support address is `maxcandela@nelera.net` (`SUPPORT_EMAIL` in
      `apps/web/app/support/page.tsx`; no "hello+" since 2026-12-18). The app
      links the support *page*, not a mailto, so the address can change without
      an app update.
- [x] Need to update the image in our web
- [x] Need to update the image in the app
- [x] Real App Store badge asset + store URL on the web page — live, not
      placeholders: `APP_STORE_URL` (`apps/web/lib/site.ts`) drives the hero
      badge (`public/download-on-mac-app-store.svg`) and both pricing CTAs.
- [x] Promo codes: told the users how to redeem, **and corrected the premise**.
      This item used to read "tell them it will be applied after the 5day free
      trial ends" — that is **false**. `currentState()` checks
      `Transaction.currentEntitlements` *first* and returns `.licensed`
      immediately, so a redeemed code unlocks on the spot and simply replaces
      the trial; the two never interact (our trial is a private app-side clock,
      not an Apple introductory offer, so Apple has nothing to defer a code
      behind). Menu gained **"Redeem Code…"**
      (`AppStore.presentOfferCodeRedeemSheet(from:)`, macOS 15+, guarded because
      SwiftPM dev targets 14; falls back to `apps.apple.com/redeem`, which is
      also the *only* route for non-consumable IAP promo codes — the sheet takes
      subscription offer codes). `/support` + home FAQ document it.
- [ ] **2.1.11 (31)** — source version since 2026-12-20 (Daniel, after
      trying the widgets: "ok looks good check all then update the
      version"). `project.yml` and `Info.plist`; the widget extension takes
      both numbers from the build settings. Over 2.1.10 (30) it has the six
      desktop widgets and Claude plan limits. **Archived 2026-12-20**
      (`build/MaxCandela-2.1.11-31.xcarchive`) at Daniel's request.
      **Daniel uploaded it from the Organizer and submitted it the same
      day:** App Store Connect shows V2.1.11+31 "Waiting for Review" and
      build 31 "Ready to Submit" in the build list (seen 2026-12-20). The
      tree it was built from was committed and merged to `main` that day
      ("ok now deploy"). **It went in with 2.1.10's description and App
      Review notes.** The notes were replaced the same day, while it waited
      for review (the field stays editable; Daniel: "ok do 1 and 2"): they
      now cover the widgets, the app group, a widget button starting the app
      without a window, and what Turn On writes in .claude with its Terminal
      fallback (`docs/app-store-listing.md`, 3,998 characters, read back
      after a reload). **The description was replaced the same way later that
      day** (Daniel: "The description in App Store Connect is still the
      2.1.10 text … fix it"): 3,998 characters with a WIDGETS section and
      the Claude plan limits, read back after a reload. The promotional
      text is unchanged. **About 1:25 PM that day the version was taken out
      of review, an eighth screenshot (the widgets) added, and submitted
      again** (Daniel: "ok add it in apple"; Claude clicked Remove, Add for
      Review and Submit for Review): "Waiting for Review" once more, build
      2.1.11 (31) attached, every text field as before. See "App Store
      screenshots".
      **`/privacy` was brought up to date and deployed that day** (plan
      limits writing in the .claude folder; widget figures kept in files on
      the Mac; dated December 20, 2026). `/support` said AI Usage and the Extra Dock "arrive in MaxCandela
      2.1.10" (twice); 2.1.10 never shipped, so both read 2.1.11 since the
      same day (deployed). Read
      back from the archive: app, widget and archive record all 2.1.11
      (31); universal; team YU66583SCF, both signatures valid, Apple
      Development as every archive before it (the export re-signs); the
      app's seven entitlements and the widget's two, no get-task-allow;
      GA secret (22 characters), RevenueCat key and Google client ID in;
      no DEBUG strings; six widget kinds; plist written before the key
      script. The archive made no provisioning calls (none in the log, no
      embedded profile, same as 2.1.10's): the App ID and profile for
      `com.maxcandela.MaxCandela.Widgets` were created by Daniel's upload
      from the Organizer. Checked that day: `swift build`
      (debug and release), 416 tests, the web's tsc, lint and build; Xcode
      Debug, Release and universal Release builds; two local ad hoc
      archives (universal, app and widget both 2.1.11 (31), no DEBUG
      strings, the app's seven entitlements and the widget's two, GA secret
      in); every widget button pressed from the shell on the test copy
      rebuilt at 2.1.11 (31), each effect read outside the app; the seven
      placed widgets captured and read. **That check found the post-build
      script running before Info.plist was written** (see "App Store
      build"): fixed in `project.yml`. Not run: the Release build itself
      (it would write into the store group's container). Done since
      (see above): `/privacy`, the App Review notes and the description. **What's New for 2.1.11 is written**
      (`docs/app-store-listing.md`, 2026-12-20, 2,892 characters, for a
      reader coming from 2.1.6; the six translations still carry the
      2.1.10 notes) and **saved in App Store Connect's V2.1.11+31 record
      the same day** (read back after a reload; "Prepare for Submission",
      no build attached yet, description and review notes still 2.1.10's), `/support`, the home page and store screenshots if widgets
      are to be shown; then Archive as usual — automatic signing will
      create an App ID and profile for `com.maxcandela.MaxCandela.Widgets`.
      2.1.10 (30) was pulled from review by Daniel the same day, so
      nothing is in the way.
- [ ] **2.1.10 (30)** — archived
      (`build/MaxCandela-2.1.10-30.xcarchive`) and uploaded to App Store
      Connect 2026-12-18 19:51 KST. **Submitted for review that evening**
      as V2.1.10+30, in place of build 2.1.9 (29) — so says
      `docs/app-store-listing.md` and commit `2314b38` ("as submitted to
      the App Store"); this file said "not attached yet" until 2026-12-20.
      Not live on 2026-12-20: the store still serves 2.1.6 (iTunes lookup).
      **Daniel pulled it from review on 2026-12-20** ("i canceled 30 so
      lets arcive the new ine"): 2.1.11 (31) takes its place, and build 30
      stays in App Store Connect unused.
      It has the 17 app
      fixes of 2026-12-18 (AI Usage crashes on a damaged log timestamp or a
      non-finite number; clipboard history and shelf overwritten when Pro
      lapses; Extra Dock placement).
      **A wrongly numbered 2.1.9 (30) with the same code is also in App Store
      Connect, uploaded 2026-12-18 morning: never attach it** (Daniel: the
      version follows the build, 30 is 2.1.10). Checked on a
      debug copy: every menu opens, the Extra Dock keeps its place over three
      restarts; AI Usage with real accounts was not.
- [ ] **2.1.9 (29)** — in review: AI Usage (free) and Extra
      Dock (Pro). **It was 2.1.8 until 2026-12-14**: 2.1.8 (28) was
      archived and **uploaded 2026-12-14** with AI Usage only
      (`apps/macos/build/MaxCandela-2.1.8.xcarchive`); Claude's key link,
      the per-provider link guides and Extra Dock came after it. Apple
      refuses a second 2.1.8 (28), so Daniel moved the release to
      **2.1.9 (29)** (archive `build/MaxCandela-2.1.9-29.xcarchive`). Build
      28 stays in App Store Connect unused; a 2.1.8 (29) archive made the
      same evening was never uploaded and was discarded. **In App Store
      Connect (2026-12-14 evening):** Daniel pulled 2.1.7 from review
      ("Developer Rejected"); Claude then turned that version record into
      **V2.1.9+29** (Prepare for Submission), attached build 2.1.9 (29)
      and replaced the screenshots with the seven new ones, then pasted the
      promotional text, description, What's New and App Review notes from
      `docs/app-store-listing.md` and saved them (checked by hash after a
      reload; keywords unchanged). The review notes there had been the
      1.0.x-era text, ending in a stray draft remark ("That last paragraph
      matters…"). **Daniel submitted it the same evening — Waiting for
      Review.** 2.1.7 never shipped, so its fixes (Search Tools, the
      RevenueCat 7934 fix, the App Volume naming) reach users in 2.1.9.
      Listing text is in `docs/app-store-listing.md`;
      its "Before submitting" list has what is still open (no real-key
      check yet). The site and og.png were moved to 29/15 before approval
      (Daniel, 2026-12-14, after submitting 2.1.9: "ok deploy"); the menu capture is 278×1018, `.menu-shot` margin −455 px. The seven store screenshots were re-made on
      2026-12-14. Name the version `V2.1.9+29` (Daniel's naming).
- [ ] **2.1.7 (27)** — set 2026-12-13: Search
      Tools, the widened rating prompt, the App Volume naming fix, the
      welcome popover's new text (it offered Window Snapping, which no App
      Store build shows; it now points at Search Tools). Pro tools run and
      screenshots re-shot 2026-12-14 (see "Smoke test of 2.1.6"). In App Store
      Connect it was named "V2.1.7+27".
      **Submitted 2026-12-14 — Waiting for Review**; it went in as
      "V2.1.7+27" and Claude changed the field to `2.1.7` the same day —
      against Daniel's naming, which he confirmed later that day (see the
      gotcha). It does **not** contain AI Usage
      (archived before it existed). Listing:
      `docs/app-store-listing.md` (What's New written), plus the six
      localizations in `docs/app-store-listing-localized.md`, which can go in
      with this version once a fluent reader has checked them.
- [x] **2.1.6 (26)** — **live on the Mac App Store since 2026-12-08**
      (iTunes lookup, 2026-12-13; still 0 ratings). Its version string shows
      as **"V 2.1.6+26"** on the store — typed that way into App Store
      Connect; the binary says 2.1.6. The Guideline 2.4.5(i) fix (File
      Shelf's pre-set ~/Downloads) passed review. Store copy installed on the
      dev Mac 2026-12-12; smoke-tested 2026-12-13.
- [x] **2.1.4 (24)** — rejected 2026-12-01 (2.4.5(i)); **uploaded 2026-11-23**
      (Daniel set the numbers; same code as 2.1.0 (22), uploaded the day
      before and now superseded — attach build 24, not 22).
- [x] **2.1.0 (22)** — uploaded 2026-11-22, superseded by 2.1.4 (24)
      (archive verified first: universal, sandboxed, seven entitlements, GA
      secret + RevenueCat key injected, no DEBUG code). This is the toolbox
      release plus the ten new tools. History: 2.0.0 (20) went to review on
      2026-11-21 with Window Snapping in it; build 21 was a 2.0.0 re-upload
      that stays unused; Daniel then chose 2.1.0. **To ship it in App Store
      Connect:** remove 2.0.0 from review → rename the version to 2.1.4 →
      attach build 24 → paste `docs/app-store-listing.md` (+ the six
      localizations) → replace the screenshots with the six in
      `assets/screenshots/store/` → Submit. The version/build change in
      `project.yml` + `Info.plist` may still be uncommitted — check git.
- [x] **1.1.8 (18)** — set 2026-10-01 for the bug
      sweep (see "Bug sweep (2026-10-01)" above). 1.1.7 is live on the store
      (iTunes lookup, 2026-10-01), so both numbers moved. Not archived yet —
      Archive → Distribute as described under 1.1.7 below, picking 1.1.8 (18).
- [x] **1.1.7 (17)** — set 2026-09-03 for the
      RevenueCat release (17 because build 16 was already spent on the first attempt). Both numbers moved, not just the build: App Store
      Connect already shows 1.1.5 as "Ready for Distribution", and Apple will
      not attach a new build to a version that has shipped, so a bare build
      bump could not be submitted. `project.yml` + `Info.plist` are in step and
      the `.xcodeproj` was regenerated. Not uploaded yet.

      **How to upload it (the archive already exists — do not re-archive):**

      ```bash
      open -a Xcode      # no project needed; Organizer is app-wide
      ```

      1. Xcode menu bar → **Window → Organizer** (⌥⇧⌘O) → **Archives** tab.
      2. Left column: **MaxCandela** → pick **"MaxCandela 1.1.7 (17)"**
         dated 2026-09-03. (It lives in
         `~/Library/Developer/Xcode/Archives/2026-09-03/`; if Organizer
         shows nothing, double-click the `.xcarchive` there.)
      3. **Distribute App → App Store Connect → Upload → Next** through the
         defaults (automatic signing, upload symbols) → **Upload**.
      4. App Store Connect → MaxCandela → **+** new macOS version **1.1.7**
         → wait for build 17 to finish processing (a few minutes) → attach it
         → "What's New" text → **Submit for Review**.

      If you would rather re-archive from source: open
      `apps/macos/MaxCandela.xcodeproj` (`xcodegen generate` first if
      `project.yml` changed), destination **Any Mac**, **Product → Archive**;
      Organizer then opens on the new archive and step 3 continues from there.
- [x] **1.1.5 (15)** — shipped; it is what `/Applications/MaxCandela.app`
      reports (checked 2026-09-03) and what the store lists as ready.
      Bump the *build* number for every upload; Apple only
      requires increasing values, so the skipped 1.1.0–1.1.4 are harmless.
      Version numbering state, as of 2026-12-20 (several different things,
      easy to confuse — check them all before assuming a fix is missing):

  | Where | Version | Note |
  |---|---|---|
  | This repo | 2.1.12 (32) | set 2026-12-20, archived that day; 2.1.11 (31) was archived, uploaded and submitted earlier the same day |
  | App Store Connect | 2.1.6 (26) "Ready for Distribution"; V2.1.12+32 "Waiting for Review" with build 2.1.12 (32), submitted 2026-12-20 3:56 PM (the record that was V2.1.11+31, which Daniel took out of review that afternoon); builds 30 and 31 unused; a wrongly numbered 2.1.9 (30) with the same code, never to be attached; builds 27, 28 and 29 unused | 2.1.6 shown as "V 2.1.6+26"; builds 21, 22 and 25 unused |
  | `/Applications/MaxCandela.app` | 2.1.6 (26) | store install, checked 2026-12-20 |
  | App Store (live) | 2.1.6 | since 2026-12-08 — the toolbox release (iTunes lookup, 2026-12-20) |

      **A fix you can't see is usually a build older than the fix** — confirm
      with `defaults read /Applications/MaxCandela.app/Contents/Info
      CFBundleShortVersionString`, and `strings …/MacOS/MaxCandela | grep <a
      literal from the change>` to prove whether the code is even in there.

      Contents of this release: `AppMenu` (copy/paste in our own dialogs);
      Purchases ▸ submenu; "Redeem Code…" hides for lifetime owners; menu
      figures restated as headroom *left*, reported **per display**; live
      updating — 0.2 s ticker while the menu is open plus `pollInterval`
      1 s → 0.25 s so the boost follows the brightness slider. Sheet centring
      is in for the payment sheet but **does not work for the offer-code
      sheet** — see the note in the DEBUG-flags section; that is an Apple
      out-of-process window, not a bug in our maths.
      Web copy updated to match (`/support` + home FAQ): menu paths say
      **Purchases ▸**, the headroom line describes "N× left", and the promo-code
      answer leads with `apps.apple.com/redeem` (works for every code type),
      naming the in-app sheet second with its subscription-offer-code limit.
      ⚠️ That limit is **asserted, not tested** — see the redemption note in the
      DEBUG-flags section; it can only be confirmed in the store-installed
      build. Correct this copy if it turns out the sheet takes Lifetime codes.
      The site states no version number, so nothing to bump.
- [x] Promo codes, the practical version (2026-07-28). **App-level promo codes
      are useless here** — they grant a free *download*, and the app is already
      free; they grant no entitlement and Apple rejects them in the in-app
      sheet. Giveaways must use **IAP promo codes** generated inside
      `com.maxcandela.pro.lifetime` (requires that IAP to be *Approved*),
      redeemed at `apps.apple.com/redeem` or Mac App Store → Redeem — **not**
      the in-app sheet, which takes subscription offer codes only. Codes expire
      28 days after generation, are single-use, production-only (never
      sandbox/TestFlight), locked to the Connect storefront's country, and fail
      if the Apple ID already owns the product. The entitlement only appears in
      the **App Store-downloaded** copy — a local `dist/` or `swift run` build
      has no receipt, so `currentEntitlements` stays empty there.
      Once redeemed, "Redeem Code…" hides itself (`StoreManager.ownsLifetime`).
- [x] Copy/paste in app dialogs (2026-07-28): ⌘V did nothing in the redeem-code
      sheet and the paywall text view because `NSApp.mainMenu` was never set —
      AppKit matches command keys against the main menu before the responder
      chain sees them, so with no Edit menu `paste:` was never sent. Fixed with
      `AppMenu` (App + Edit menus, nil targets → first responder), installed in
      `applicationDidFinishLaunching`. Also: the StoreKit sheets now centre
      themselves. A sheet hangs off its parent window's top edge, and the
      invisible anchor window carried a fixed `+120` offset tuned for the
      payment sheet, so the differently-sized redeem sheet sat off-centre —
      `centerAttachedSheet` now measures the sheet and nudges the anchor.
- [x] **Bug sweep (2026-10-01)** — build + 55 tests + `tsc` + `npm run build`
      pass; brightness changes below still need the on-hardware check.
      App: `refreshTargets()` now returns unless the boost is running — the
      thermal notification called it while off/licence-suspended, so another
      app's HDR content plus a thermal transition put the lift on the glass
      with no poll to take it off (and burned the idle-cooling credit). A
      purchase calls `enforceLicense()` so a suspended boost comes back
      (purchases never reach `Transaction.updates`). A display that leaves
      the boost set while still attached fades back to 1.0 instead of keeping
      its lift. Triggers are re-parked (`EDROverlayWindow.place(on:)`) on
      every screen change. A refused lift is not retried until its target
      moves (was 2 log lines per 0.25 s poll). The click handler only ever
      switches ON after its licence check. `brandIcon` skips `Bundle.module`
      inside a `.app` — `bundle-macos.sh` ships no SwiftPM resource bundle,
      and the accessor `fatalError`s without one, so `dist/MaxCandela.app`
      crashed at the first-run popover on any Mac but the build machine.
      Web: `sessionStorage` read guarded (blocked site data crashed the page);
      boost drops when `(dynamic-range: high)` turns false; analytics side
      effects moved out of the state updater and GA off under `next dev`;
      `/privacy` lists `paywall_shown` and RevenueCat's technical headers +
      signed purchase record; `/terms` date → July 27, 2026 (last material
      change); `app/not-found.tsx` stops the 404 inheriting `index` + the
      home canonical. Workflow: IndexNow diffs against the last *successful*
      deploy (cancelled pushes no longer drop routes), submits nothing when
      no web file changed, everything on a manual run.
      `tsconfig.tsbuildinfo` untracked + ignored.
- [x] **Third SEO pass (2026-10-01).** Run with the `claude-seo` plugin's
      audit methodology. Landed: `BreadcrumbList` + a visible breadcrumb trail
      on all five secondary pages (`LegalShell` now *requires* a `path`, the
      same forcing function `pageMetadata` uses — pass `""` only for the 404,
      which has no canonical URL and so gets the trail without the markup);
      `TechArticle` on `/how-it-works/` with `datePublished`/`dateModified`
      read from git by `lib/git.ts`, the helper `app/sitemap.ts` now shares,
      so a route's `<lastmod>` and its schema `dateModified` are the same
      value **by construction** (two freshness dates that disagree is what
      gets the signal discarded); `Organization` gained `description` + a
      `contactPoint` pointing at `/support/`; `/support/`'s `<h1>` was the
      bare word "Support" and now carries the terms the page answers for.
      Caveat on the git dates: they are file-granular, so editing a page's
      source for a non-content reason (adding this schema did exactly that)
      moves its `dateModified`. Accepted — the alternative is a hand-kept
      date that silently rots.
      Two real bugs fixed. (1) The 404 set `title`/`robots`/`canonical` but
      not `description` or `openGraph`, so Next's shallow merge handed it the
      **home page's** `og:title` and `og:url` — a dead link pasted into Slack
      unfurled as the home page and hid that it was broken. Same shallow-merge
      root cause as the 2026-08-27 canonical bug, one file further on.
      (2) `next/script strategy="afterInteractive"` makes Next emit
      `<link rel="preload" as="script">` for gtag.js into every page's head,
      and Chrome prioritises a preloaded script — a third-party tag was
      competing for bandwidth with the LCP comparison image. `lazyOnload`
      drops the preload entirely (verified in the built HTML, not assumed);
      the cost is that a visitor who leaves before `window.onload` is not
      counted.
      Deploy weight **12.4 MB → 2.0 MB**, from the asset move above.
      Deliberately **not** done, with reasons: no new `FAQPage` anywhere —
      Google fully retired the FAQ rich result on **2026-05-07**, so it earns
      nothing in Google and no AI provider has confirmed consuming it (the
      existing home-page block stays; removal is not recommended either, and
      the comment above it now says so instead of claiming a Bing/AI benefit);
      no `HowTo` on `/how-it-works/` despite the title, retired Sept 2023; no
      `llms.txt` — Google's own docs say Search ignores it, and MaxCandela is
      not a developer-docs site, which is the one place it demonstrably helps.
      Converting `app/page.tsx` off `'use client'` was measured and dropped:
      the page's own chunk is **8 KB gzipped** of a ~160 KB first load, so it
      is framework weight, not page weight.
- [x] *(2026-12-13: consent bar + Consent Mode v2 built — see "Cookie
      consent" under SEO / metadata / analytics. A Google-certified CMP is
      **pointless for now**: AdSense rejected maxcandela.com on 2026-10-20
      ("Needs attention — Low value content", seen in the console
      2026-12-14), so no ads serve anywhere and a Google consent message
      would only stack a second banner on European visitors. Fix the content
      and request review first; add the CMP when approved. AdSense also shows
      ads.txt "Not found" — stale: `/ads.txt` is live with the right
      publisher line. The original note follows.)*
      GDPR/ePrivacy: GA cookies are live and there is still no consent
      mechanism. *(2026-08-27: the AdSense loader is now gone, which removes
      the certified-CMP requirement and the ad cookies — this is back to a
      plain GA-cookie question. Options: a consent banner, or switch to
      cookieless analytics. Lower urgency than it was, not zero.)*
      *(2026-10-07: AdSense is back, so the certified-CMP requirement for
      EEA/UK ad serving and the ad cookies are back with it.)*

- [x] **Second SEO pass (2026-08-27).** New page **`/how-it-works/`** —
      "How to make your MacBook screen brighter than max", the informational
      query a competitor's blog currently owns. Built only from facts this repo
      has hardware-verified (the SDR-compensation finding, the encoded-gain
      colour problem, panel heat being invisible to `thermalState`); it names
      no competitor, so nothing in it needs checking against someone else's
      pricing page. Added to `sitemap.ts`, the footer, `LegalShell`'s nav and
      the home FAQ. Also: all five `<h2>`s on the home page carry a topic word
      now (they were pure copywriting — the keywords sat in the 12px eyebrow
      spans); `.legal p + p` got a margin, since every older legal page happens
      to use one paragraph per heading and the gap had never shown; footer
      links to the store on all six routes (only the home page linked out
      before); `APP_STORE_URL` lost its `/us/` segment, since Apple 301s the
      country-less form to the visitor's own storefront (verified) and the
      hardcoded one sent everyone to USD pricing.
- [x] **Browser demo is macOS-gated (2026-08-27).** It was gated on
      `(dynamic-range: high)` alone, which matches on iPhone 12+ and many HDR
      Android phones — so the toggle lit up on a phone, and the fullscreen
      multiply overlay really engaged, for a macOS-only product whose FAQ calls
      the demo "an honest test" of whether the app will work. `BoostProvider`
      now detects the platform (`userAgentData.platform`, falling back to
      `navigator.platform` + `maxTouchPoints === 0` so iPadOS's Mac-spoofing UA
      doesn't pass) and shows a distinct "open this on a MacBook Pro" state.
      Priming is gated on it too — no reason to play HDR video on a phone
      battery. Long status text moved out of the pill into a line beneath it.

### Outstanding — console-side, Daniel only (from the 2026-08-27 SEO audit)

None of these are code; all were verified live on 2026-08-27.

- [x] *(Verified 2026-12-04: `http://maxcandela.com/` now 301s to
      `https://`.)* **Enforce HTTPS on GitHub Pages.** `curl -sSI http://maxcandela.com/`
      returns `200`, not a redirect — every page is reachable over plain HTTP,
      and the Pages API reports `"https_enforced": false`. Repo Settings →
      Pages → check **Enforce HTTPS**. This also fixes the legacy
      `dkim0910.github.io/maxcandela/` redirect, which currently points at
      `http://`.
- [x] *(Verified 2026-12-04: `https://www.maxcandela.com/` completes TLS and
      301s to the apex.)* **Fix or remove the `www` record.** `www.maxcandela.com` resolves to the
      Pages IPs but the certificate covers the apex only (`CN = *.github.io` is
      served), so a browser shows a full "connection is not private"
      interstitial before the (correct) 301 ever runs. Either re-save the
      custom domain in Settings → Pages to reissue a cert covering `www`, or
      delete the `www` DNS record so it stops resolving.
- [x] **App Store privacy label fixed (2026-09-03).** It read "Data Not
      Collected" for a month while 1.1.5 sent GA4 events. Now declares
      **Identifiers → User ID + Device ID**, **Purchases → Purchase History**,
      **Usage Data → Product Interaction**, each "Analytics / not linked to
      identity / not used for tracking". Label edits publish immediately, so
      the listing is a few days *ahead* of the live build on the two
      RevenueCat items (Purchases, User ID) until the next build ships —
      over-declaring is harmless; the reverse was the compliance problem.
- [x] *(2026-12-13: shipped inside 2.1.6 — the store-installed build carries
      `RCPublicAPIKey` and the GA secret, checked in its Info.plist. 1.1.7
      was never uploaded. Left: open the RevenueCat dashboard and confirm
      real customers arrive with `license_state`. The original note
      follows.)*
      **RevenueCat: upload + submit.** Everything up to the upload is done
      (2026-09-03): the **1.1.7 (17) archive is built** — universal, sandboxed,
      both keys injected, verified — and sits in Xcode's Organizer as
      "MaxCandela 1.1.7 (17)" under 2026-09-03. Remaining: Organizer →
      Distribute App → App Store Connect → Upload (the CLI export/upload was
      refused by the tooling's permission layer, so this is Daniel's click),
      then attach the build to a new 1.1.7 version and submit. The archive
      was built from the **uncommitted** working tree — commit that exact
      state before or right after uploading so the store build matches a
      commit. After release, verify with a sandbox purchase from the App
      Store-installed build — the customer should appear under Customers with
      `license_state`, the purchase under sandbox data. The test customer the
      verification runs created (`8D0B…`) was deleted, so Customers starts at
      0. Expect the "Trials" chart to stay empty by design (see "Conversion
      tracking").
- [x] *(Checked in the Bing console 2026-12-04: **verified** — via the GSC
      import, which is why the site carries no file or meta tag. Sitemap
      submitted 11/29, crawled 12/1, Success, 7 URLs. 3 impressions / 0
      clicks over Sep–Dec. Its two "Moderate" recommendations — identical
      titles and identical meta descriptions — each list exactly two URLs,
      `http://` and `https://maxcandela.com/`, with the *old* home-page
      title; that is the pre-HTTPS-enforcement scan, not a real duplicate,
      and should clear on Bing's next scan. The original note follows.)*
      **Bing Webmaster Tools: verify + submit.** Nothing exists yet
      (`/BingSiteAuth.xml` → 404, no `msvalidate.01`). Daniel chose the
      *Import from Google Search Console* flow — worth knowing Bing's own docs
      say that import re-validates against continued GSC access, so if Google
      access is ever revoked the site needs re-verifying another way. The
      durable alternative is dropping `BingSiteAuth.xml` into `apps/web/public/`
      (the IndexNow key file already proves that path publishes at the root).
      After verifying: submit `sitemap.xml`, run URL Inspection on the home
      page, and check **IndexNow** — early submissions returned `202` ("key
      pending validation"); the 2026-09-03 deploy got `200`, so the key has
      validated.
- [ ] **`/how-it-works/` rewritten for clicks (2026-12-14) — measure it.**
      Search Console, Sep 12 – Dec 11: the site had 15 clicks from 940
      impressions, and this page had **833 of them at average position 11.1,
      CTR 1.2%** ("how to make macbook screen brighter than max": pos 7.0,
      4.3%; "…your screen…": pos 25.6, 0%). Ranking, not the snippet, was the
      main problem, so the page gained what the pages above it have: a short
      answer at the top, the two free settings, an Apple-sourced brightness
      table per model (sources in the file header), "Which Macs", and an
      "Is it safe?" section for the safety query. `<title>` adds "(safely)";
      the h1 is unchanged. After it deploys: URL Inspection → Request
      Indexing on `/how-it-works/`, then compare position and CTR in ~4
      weeks. Same day: **`/brightintosh-alternative/`** built ("brightintosh"
      showed impressions at position 50) — sitemap + footer, same layout as
      the Vivid page, every BrightIntosh claim sourced and dated in its
      header comment (US listing v6.0.13: free download, 3-day trial,
      "Activate BrightIntosh" $1.99 one-time; GPL-3.0 on GitHub). Request
      Indexing on it too after the push. Also that day:
      `/betterdisplay-alternative/` re-checked against its four sources (all
      claims unchanged; added "not a subscription" and "the boost needs Pro
      after the trial"), and the three comparison pages now link each other
      and are linked from the home page's FAQ footer. **Pushed to `main`
      2026-12-14 at Daniel's request**, together with the cookie consent bar
      and the Search Tools menu image / og.png — so the site shows Search
      Tools a few days before 2.1.7 is in the store.
      **Second round the same day, after an SEO/GEO audit** (Daniel: "fix
      all"): `/how-it-works/` rebuilt answer-first (byline, contents box,
      App Store + demo buttons, the before/after slider, a four-app table,
      every model figure linked to Apple); four new guides (see the LegalShell
      route list) built only from Apple's pages, the man pages and this
      file's own measurements — sources in each file's header; the comparison
      pages lost their shared template sentences, and the BrightIntosh page
      stopped calling MaxCandela closed source (the repo is public, MIT);
      `/about/` gained an open-source section; the home FAQ's safety answer
      no longer contradicts Apple 101865; `SoftwareApplication` gained a free
      Download offer, `billingDuration` on Monthly, GitHub in `sameAs`; the
      home slider is lazy (the LCP is the hero `<h1>`, measured), dropping
      two 1240-px image preloads; the home `<title>` fits 60 characters;
      AdSense loader paused. **Not done, deliberately:** a changelog (no
      reliable release dates on record) and `llms.txt`. **Author = Nelera**
      (Daniel's call, 2026-12-14: no personal name on the site). Nelera is the
      App Store seller name; `DEVELOPER_NAME` in `lib/site.ts` drives the
      guide bylines, the footer, `/about/`'s "Who makes it" and the
      `#developer` Organization node that the app and articles cite as
      `author`. Plain text only — nelera.net is a personal portfolio.
      After it deploys, Request Indexing on the four new guides and the
      rewritten `/how-it-works/`.
- [ ] **Google Search Console: resubmit the sitemap and read Page Indexing.**
      Do this *after* the canonical fix deploys — before it, the four secondary
      pages will keep reporting as "Alternate page with proper canonical tag"
      and any Request-Indexing quota spent on them is wasted.
- [x] *(2026-11-22: `/betterdisplay-alternative/` built — see "BetterDisplay
      follow-ups". The Vivid page below is still not.)*
- [x] *(2026-12-04: `/vivid-alternative/` built — sitemap + footer, same
      layout as the BetterDisplay page. Every Vivid claim is sourced and dated
      in the file's header comment: its App Store listing (2.19), the US
      store page's IAP price ($14.99) and getvivid.app (€10 / €40 / €60,
      Setapp, M5 Pro/Max "supported"). Their site and listing contradict each
      other on Studio Display XDR and the 13″ M1 MacBook Pro, so the page
      states neither. **Needs Daniel's read before it merges to `main`**
      (auto-deploys). Its sitemap `lastmod` falls back to 2026-08-27 until the
      file is committed. The original note follows.)*
      Content: a `/vivid-alternative/` comparison page is the highest-value
      addition still outstanding (competitors rank for "Vivid alternative" with
      dedicated pages). **Not built** — it requires competitor pricing and
      feature claims that must be checked by hand before publishing, not
      guessed. Decide the claims, then it's a straightforward page; the
      informational sibling, `/how-it-works/`, is already live in the repo.
- [x] *(2026-11-21: built as `ReviewPrompt` — see "Beyond the boost". The
      original note follows.)* App Store ratings: the listing has **0 ratings after ~5 weeks**, and the
      app never asks — `grep -rn 'SKStoreReviewController\|requestReview'
      apps/macos/Sources/` finds nothing. Ratings are an App Store ranking
      input and the most visible trust signal on the product page. Worth adding
      behind a conservative trigger (licensed user, after N successful boost
      sessions, never in DEBUG, never gated on the boost working). Not built —
      it changes shipping-app UX and needs a release, so it is Daniel's call.
- [x] `npm run lint` fixed (2026-12-13): `eslint .` with a flat
      `eslint.config.mjs` (`eslint-config-next` core-web-vitals +
      typescript). ESLint is held at 9 — the React, import and a11y plugins
      don't declare ESLint 10 support. `@next/next/no-img-element` is off
      (static export has no image optimizer). It found three real errors:
      a ref written during render in `BrightnessUnlocker.tsx` (moved into an
      effect) and two intended read-after-hydration `setState`s (disabled
      inline with the reason). CI runs it.

Keep this list current as work lands.

## Gotchas

- **`xcodebuild` registers what it builds with Launch Services**, and since
  the widgets that means a widget provider: a plain Debug or Release build
  anywhere on disk shows up in `pluginkit -m -p com.apple.widgetkit-extension`
  as `com.maxcandela.MaxCandela.Widgets`, i.e. as the store app's widgets,
  from a build that can't open the group. After a build that isn't going to
  be archived: `pluginkit -r <…>.appex`, `lsregister -u <…>.app`, delete the
  product (`scripts/smoke/widget-test-copy.sh` does). Found 2026-12-19.

- **A date saved as seconds since 1970 and read back is not bit-for-bit the
  same** unless it is a whole second, so `==` on a decoded `Date` fails now
  and then. The widget feed compares encoded bytes and the focus check has a
  tolerance; tests that compare what was read with what was written use
  whole seconds (`wholeNow` in `WidgetTests`).

- **The App Store Connect version field is Daniel's to name: "V<version>+<build>"**
  ("V2.1.9+29"), shown to customers verbatim ("V 2.1.6+26"). That is on
  purpose (Daniel, 2026-12-14: "that's what this build should be called") —
  do not "correct" it to the plain `CFBundleShortVersionString`.

- **`defaults write com.maxcandela.MaxCandela …` edits the *store* app's
  sandbox container**, not the plist an unsandboxed dev build reads: the
  `defaults` CLI redirects a bundle ID to its container when one exists. A
  bare `swift run` / `.build/debug/MaxCandela` has no bundle ID and reads
  **`~/Library/Preferences/MaxCandela.plist`** (the process name — checked
  2026-12-14: the welcome text followed that file, not the next one);
  `defaults write ~/Library/Preferences/MaxCandela <key> …` seeds it. An
  Xcode build has the bundle ID: there pass the file path
  `~/Library/Preferences/com.maxcandela.MaxCandela`.
  Getting this wrong silently tests stale values *and* writes test values into
  the user's real install (found the hard way 2026-11-22).

- **The EDR trigger is drawn at 30 Hz, never at the display's own rate**
  (`MetalRenderer.frameRate`). At 120 Hz the drawables could all stay in use,
  and `nextDrawable()` then waited a whole frame on the main thread every
  frame: 490 of every 500 ms, measured 2026-12-20. Timers and Apple Events
  still ran, so the app looked alive, but `DispatchQueue.main` and every
  main-actor `Task` waited up to 12 s. A heartbeat from a background queue
  (`DispatchQueue.main.async` against `CFRunLoopPerformBlock`) is what showed
  it; `sample` misled, because it attached after the stall.
- EDR headroom is **dynamic**. Code that samples it once and caches will clamp
  wrong. Observe it.
- EDR requires a float pixel format (`.rgba16Float`) *and* an extended-linear
  colorspace. Miss either and values >1.0 just clip to white with no boost.
- Overlay windows must be click-through (`ignoresMouseEvents = true`), high
  window level, and joined to all Spaces, or they'll steal input / vanish in
  fullscreen.
- SwiftPM executable targets can build AppKit apps, but a bare binary isn't a
  bundle — some behaviors (LSUIElement, icon) need the `.app` wrapper. That's
  why bundling scripts are on the list.
- **Never run `npm run build` while `next dev` is serving** — they share
  `.next/`, and the build yanks compiled chunks out from under the dev server
  ("Cannot find module './NNN.js'"). Cure: stop dev, `rm -rf apps/web/.next`,
  restart. Use `npx tsc --noEmit` for verification while dev is running.
- A menu that is open runs the run loop in **event-tracking mode**, where a
  plain `scheduledTimer` (default mode) never fires. Timers meant to update an
  open menu must be `RunLoop.main.add(timer, forMode: .common)`. `showMenu()`
  brackets its ticker around `performClick`, which blocks for exactly as long
  as the menu is on screen. While that ticker runs, `refresh()` is a hot path —
  don't insert/remove menu items or rebuild images in it unless they changed.
- **A tracking area whose owner is not an NSView/NSResponder** gets plain
  AppKit selectors (`mouseEntered:`), but a bare `@objc func
  mouseEntered(with:)` on an NSObject exports `mouseEnteredWith:` — the
  first hover crashes the app with "unrecognized selector". Write
  `@objc(mouseEntered:)` (and `mouseExited:`, `mouseMoved:`). It shipped to
  the test copy once, in the Extra Dock's grab handle (2026-12-14).
- Gamma changes must never be applied as hard table swaps in a loop — each
  swap reads as screen flicker. Fade via the 30 Hz animator; likewise debounce
  `didChangeScreenParametersNotification` (our own EDR engagement fires it).
- `NSWindow`'s `screen:` initializer variant traps in Swift subclasses on
  newer macOS ("unimplemented initializer") — call the base designated
  `init(contentRect:styleMask:backing:defer:)` with global coordinates instead.
- **`apps/web/public/sw.js` is a kill switch — do not delete it as unused.**
  maxcandela.com was a GoDaddy Website Builder page before GitHub Pages, and
  it registered a Workbox worker at `/sw.js` that browsers kept. While that
  URL was a 404 the worker never updated and served this site's images from
  its own cache: on 2026-12-14 Daniel's Chrome showed the 2026-11-21 menu
  capture after the 29-tools deploy. Ours replaces it, clears its caches and
  unregisters (deployed `1483fa6`; reproduced and checked on localhost with a
  stand-in worker — the first visit after it still shows the old file, the
  next is clean). Nothing on the site registers a worker; keep it that way,
  or the two would fight over the same URL.
- Hydration-mismatch warnings citing `data-*` attributes on `<html>`/`<body>`
  are browser extensions (Grammarly etc.), not bugs — both elements carry
  `suppressHydrationWarning` in the root layout.
