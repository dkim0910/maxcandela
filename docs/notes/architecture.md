# Native app architecture (apps/macos)

The short version is in `CLAUDE.md`.

```
main.swift            → MenuApplication bootstrap, .accessory activation policy
PreviewFilm           → DEBUG only: moves the real pointer through a scripted visit
                        while the App Store preview is filmed (`release.md`)
StayOpenMenu          → rows marked `.stayingOpen()` run without closing the
                         menu. MenuApplication (our NSApplication) keeps the
                         click from the menu. Also closeFirst(then:), for a
                         dialog that needs the menu gone, and the "Copied"
                         flash. See "The menu stays open" in tools.md.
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
                         note in history.md.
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
                         (2026-12-13) a tool-use route (see history.md)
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
                         CurrencyTool (+ ExchangeRates, MoneyText),
                         WorldClockTool, MonthCalendarTool, AudioTool,
                         SystemTool (+ SMCSensors, SMCConnection, FanControl,
                         FanHelper; repo builds only), AIUsageTool (+ AIUsage, AIUsageClient,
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
                         the extension. First in 2.1.12 (32).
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
                         (what each widget is handed + its pure logic),
                         WidgetSwitches (the Switches tiles, and what a
                         press sends).
                         Foundation only. Tools/SystemStats is shared the
                         same way; Tools/AIUsageWidgetFeed turns a report
                         into what the AI Usage widget shows.
WidgetExtension/       → (outside Sources/, Xcode-only target
                         MaxCandelaWidgets) the six WidgetKit widgets. See
                         widgets.md.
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
