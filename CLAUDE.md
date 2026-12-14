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
27 tools (14 free, 13 Pro — see "The toolbox pivot").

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
`app/page.tsx` is the marketing page (hero, `#tools`, `#pro`, `#display` with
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
                         loop (CADisplayLink via NSView.displayLink); clears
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
                         SystemTool, DesktopTool; Pro (ProGate):
                         MenuBarHiderTool, WindowSnapTool (hidden when
                         sandboxed), ScreenshotTool, ScreenTextTool (twice:
                         text and codes), ShortcutsTool, CalendarTool,
                         BluetoothTool, FileShelfTool, WindowDimmerTool,
                         AppVolumeTool. The list that counts is
                         `MenuBarController.tools`. See "The toolbox pivot"
                         and "Ten more tools".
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
swift test                  # unit tests — 318 across 21 suites (one per file in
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
# In App Store Connect type the version as the plain CFBundleShortVersionString
# ("2.1.7") — 2.1.6 went live as "V 2.1.6+26", shown verbatim on the store.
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
  CSS px; since 2026-11-22 the next release's sandbox-gated flat menu, 997 pt since Search Tools,
  cropped by the hero's fade via a −434 px bottom margin) since 2026-11-22. The HTML drawing it replaced had drifted (no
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
- **Not checked:** phone widths (breakpoints exist at 600–900 px but nobody
  has looked), and the page under the live boost demo.
- **Known stale asset:** the before/after screenshots show the *old* welcome
  popover text. Re-shoot them (`assets/screenshots/`, then
  `scripts/optimize-web-images.sh`).

**App Store screenshots (2026-11-21; new set 2026-11-22).** `scripts/make-app-screenshots.sh`
regenerates all six into `assets/screenshots/store/` (2880×1800, opaque PNG):
toolbox, calendar, focus/breaks, clipboard, present (desktop/keep
awake/dimmer), generate/clocks. Captures run with `APP_SANDBOX_CONTAINER_ID`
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
itself (the old before/after pair is stale), the clipboard panel, and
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
   cause of the delay was not pinned down. **Shortcuts app itself not run**:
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
  call, 2026-11-22, over the recommendation): 997 pt — taller than the space
  under the menu bar on a 14″ MacBook Pro (~949 pt) or 13″ Air (~923 pt),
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
  margin −434 px so the hero keeps its height) and og.png were re-made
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
`Resources/MaxCandela.entitlements` (six keys: sandbox, network client,
calendars, Bluetooth, user-selected files read-write,
audio input), and an app-icon asset
catalog at `Resources/Assets.xcassets` (generated from `make-icon.swift`'s
PNGs). A post-build script injects `GA_API_SECRET` and `RC_PUBLIC_API_KEY`
from the repo-root `.env` before signing (same as the CLI bundler). `Bundle.module` (icon load) is guarded
by `#if SWIFT_PACKAGE` so it compiles under both SwiftPM and Xcode.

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
- [ ] **RevenueCat rejected the store receipt — fixed in 2.1.7, verify after
      release.** The live 2.1.6 logged "There was an unknown backend error.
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
      Lifetime and Monthly packages. **After 2.1.7 is installed from the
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
- [x] Support address is `hello+maxcandela@nelera.net` (`SUPPORT_EMAIL` in
      `apps/web/app/support/page.tsx`; the `+` is percent-encoded in the
      mailto). The app links the support *page*, not a mailto, so the address
      can change without an app update. Verify the alias actually delivers.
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
- [ ] **2.1.7 (27)** — current source version, set 2026-12-13: Search
      Tools, the widened rating prompt, the App Volume naming fix, the
      welcome popover's new text (it offered Window Snapping, which no App
      Store build shows; it now points at Search Tools). Pro tools run and
      screenshots re-shot 2026-12-14 (see "Smoke test of 2.1.6"). In App Store
      Connect **type the version as `2.1.7`** — not "V 2.1.7+27". Listing:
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
      Version numbering state, as of 2026-12-13 (several different things,
      easy to confuse — check them all before assuming a fix is missing):

  | Where | Version | Note |
  |---|---|---|
  | This repo | 2.1.7 (27) | 2026-12-13 — not archived yet |
  | App Store Connect | 2.1.6 (26) "Ready for Distribution" | shown as "V 2.1.6+26"; builds 21, 22 and 25 unused |
  | `/Applications/MaxCandela.app` | 2.1.6 (26) | store install, checked 2026-12-13 |
  | App Store (live) | 2.1.6 | since 2026-12-08 — the toolbox release |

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

- **The App Store Connect version field is shown to customers verbatim.**
  2.1.6 went live as "V 2.1.6+26" because that is what was typed there. Type
  the plain `CFBundleShortVersionString` ("2.1.7").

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
- Gamma changes must never be applied as hard table swaps in a loop — each
  swap reads as screen flicker. Fade via the 30 Hz animator; likewise debounce
  `didChangeScreenParametersNotification` (our own EDR engagement fires it).
- `NSWindow`'s `screen:` initializer variant traps in Swift subclasses on
  newer macOS ("unimplemented initializer") — call the base designated
  `init(contentRect:styleMask:backing:defer:)` with global coordinates instead.
- Hydration-mismatch warnings citing `data-*` attributes on `<html>`/`<body>`
  are browser extensions (Grammarly etc.), not bugs — both elements carry
  `suppressHydrationWarning` in the root layout.
