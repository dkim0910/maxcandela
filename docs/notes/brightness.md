# Brightness: the boost, the heat guard, Extra Dim, Warmth

The rules are in `CLAUDE.md`; this is the reasoning and the measurements
behind them.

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

**Escalation path, not needed so far:** capture-and-remap — use
`ScreenCaptureKit` to sample the framebuffer, re-render it multiplied into EDR
range, and present that. Accurate, but heavy: needs Screen Recording
permission, more GPU, and careful latency handling. Not built, because table
values above 1.0 work on the hardware we have. What it would cost and when to
build it: `docs/boost-coverage.md`.

Private-API fallback (evaluate only if EDR proves insufficient on some panels):
`DisplayServices` / `CoreDisplay` (`DisplayServicesSetBrightness`,
`CoreDisplay_Display_SetUserBrightness`). These control *native* brightness, not
above-cap boost, and are private — prefer the public EDR path. Do not ship
private APIs without a clearly documented reason here.

### Thermal handling (no fan control in the App Store build)

The boost is a heat source. The App Store app **cannot control fans**: SMC access needs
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

**Measured 2026-12-22** (M1 Pro 16", macOS 26.6.2, a small ad-hoc signed probe):

| | Not sandboxed | Sandboxed |
|---|---|---|
| Read the fans (`F0Ac`, `F0Mn`, `F0Mx`, `F0Tg`) | works, no root needed | refused (`0xe00002e2`) |
| Set the fan mode (`F0Md`) as an ordinary user | refused, needs root (`0xe00002c1`) | not reached |

- With `com.apple.security.temporary-exception.iokit-user-client-class` =
  `AppleSMCClient`, reading works in the sandbox too. Apple has to approve such
  an exception; search results describe it being turned down for a fan and
  temperature reader (forums thread 110378, which could not be opened to check).
- CPU temperature can also be read in the sandbox through IOKit's HID sensor
  calls (63 sensors answered), but those are private API: Guideline 2.5.1.
- iStat Menus, the closest precedent: its store version "can not control fan
  speeds", and shows temperatures and fan speeds only with a helper downloaded
  from the maker's own site (bjango.com/help/istatmenus7/macappstore/ and
  /helper/, read 2026-12-22).
- Reading is built, for repo builds only: `Tools/SMCSensors.swift`. So is
  control, since 2026-12-23: "Fan control in repo builds" below.
- Control has no such route: Guideline 2.4.5(v), "They may not request
  escalation to root privileges or use setuid attributes."

**Fan control in repo builds (2026-12-23, M1 Pro 16", macOS 27.3.1).** System ▸
Control the Fans… asks for the administrator password and puts a "Fans at Least"
slider in the menu. `FanControl` (the app) starts this same program as root
through `osascript` with `--fan-helper`; `FanHelper` reads percentages from a
Unix socket and writes the SMC. Nothing is remembered between launches.

- **Setting a speed works as root:** `F0Md` = 1, then `F0Tg`. The fans started
  about 4 s later and reached the 2,999 rpm asked for within 6 s. This Mac has
  no `Ftst` key, which other tools need first on some chips.
- **`F0Md`:** 0 is macOS deciding, 3 is macOS keeping the fans off. It also
  reads 3 straight after 1 is written while the fans stand still.
- **`F0Mn` is read-only** (attributes 0x84, no write bit), so "macOS decides, but
  never below X" can't be asked for. **Do not replace `FanGovernor` with a plain
  fixed speed:** while the fans are held macOS can't speed them up. On a warm
  chip (78°C and up) it gives them back for 4 s and holds at least what macOS
  asked for there.
- **Those looks happen when the answer may have changed, not on a clock. Do not
  simplify that back:** the chip 4°C hotter or cooler (averaged over 15 s) than
  at the last look, or 5 minutes gone by, and never less than 30 s apart. The
  first version looked every 30 s. With the chip at 82 to 90°C and macOS wanting
  no fans, each look stopped them dead, and from a standstill they need about
  13 s to be back at speed: they stood still in 32 of 85 readings a second
  apart, while the boost was on.
  `testAWarmChipDoesNotStopTheFansOverAndOver` guards it.
- macOS on its own left the fans off up to 87°C in short bursts, and started
  them at 1,522 and 1,643 rpm after about a minute of full load near 80°C.
- **The socket is the kill switch.** It closes when the app quits or crashes,
  and the helper hands the fans back and exits. Killing the root helper itself
  with `kill -9` leaves the fans at their last speed.
- **Seen on hardware (2026-12-23, a 37-second session, chip at about 60°C):**
  the slider at about 50% and at 100% (4,286 and 4,764 rpm, the fans' limits),
  and macOS back in charge, fans off, within about 2 s of returning to Auto.
- **Quitting while the fans are held** (50%, chip at 87°C): macOS had them back
  within 2 s, and the root helper was gone.
- **Not seen yet:** a sleep. A crash was (`kill -9`, 2026-12-23, below).

**More fan while the boost is on (2026-12-23, repo builds).** Daniel: "when we
turn on the boost lets up the fans a bit + auto so its like 20% more fan".
System ▸ "More Fan While Boosting", on by default.

- Each fan runs at what macOS wants plus a share of its own range
  (`FanGovernor.Request.extra`); a fan macOS keeps off counts from its slowest
  speed. The slider's floor and this don't add up: the faster one counts.
- **Three levels, set only by `ProcessInfo.thermalState`**
  (`FanControl.boostExtra(for:)`): 5% while the boost is on (1,639 and
  1,661 rpm where macOS wants none), 80% at "serious" (3,740 and 4,100), 100%
  at "critical".
- **Not by time or by the panel estimate; don't bring that back.** For an hour
  on 2026-12-23 it was a ramp over `ThermalMonitor.exposure`: 5% more every
  minute or two, 70% after half an hour of any boost. It worked as calculated
  and Daniel turned it down as far too noisy.
- So in normal use the fans stay at 5%: the boost's own heat does not move
  `thermalState` ("Thermal handling" in CLAUDE.md).
- It follows `BrightnessController.isEnabled`, so it goes on while the heat
  guard holds the boost back, and stops when the boost is switched off or
  paused for battery or an app.
- The password is asked for a second after the boost first comes on in a run,
  and once only: Cancel means no until the next launch or the row is switched
  on again. Boost off while it is asked for takes the question away.
- `FanGovernor` now also looks at what macOS wants on a cool chip while the
  fans are still held faster because of an earlier wish. Before, one hot
  minute left them loud until the setting changed.
- **What it does for the panel is unknown.** There is no panel thermometer, and
  `ThermalMonitor.exposure` does not count the fans, so the boost is eased as
  early as before. Don't promise a longer boost.
- **Smoke-tested on hardware (2026-12-23, MaxCandela Local, M1 Pro 16", macOS
  wanting 1,522 and 1,643 rpm; read from the SMC and the gamma table):**

  | Step | Fans asked for | Screen |
  |---|---|---|
  | boost on | 1,661 / 1,805 | 4.0× |
  | "serious" (forced) | 3,759 / 4,239 | 2.5× |
  | "critical" (forced) | 4,296 / 4,744 | 80% of normal |
  | heat over | 1,661 / 1,805 | 4.0× |
  | widget 50%, then Auto | 2,897 / 3,121, then 1,661 / 1,805 | 4.0× |
  | boost off | macOS again | normal |
  | app killed with `kill -9` at 50% | macOS again within 4 s, helper gone | normal |

  The heat was forced (`MAXCANDELA_FORCE_THERMAL`, `testing.md`) and picked up
  by switching the boost off and on. macOS reporting it by itself in the middle
  of a boost is covered by `testTheFansFollowMacOSWhileTheBoostIsOn` only.
- **Seen on hardware with the fixed 20% that came first (2026-12-23,
  MaxCandela Local, M1 Pro 16"):** boost on at Auto asks for 2,058 and 2,148 rpm within a second; 50% wins over it (2,897 and
  3,121) and stays when the boost goes off and on; Auto falls back to the 20%.
  Five minutes of boost with the new looks, chip at 80 to 96°C: three looks,
  the fans never stood still, held at 2,081 and 2,292 (macOS wanted 1,522 and
  1,643). **Not seen with the new looks:** a warm chip on which macOS wants no
  fans at all, the case that went wrong; that is covered by the unit test only.

**Battery temperature gone on macOS 27.3.1 (found 2026-12-23, M1 Pro 16").**
`AppleSmartBattery` no longer has a `Temperature` property, at the top or
inside `BatteryData`, and neither do `AppleSmartBatteryManager` and
`IOPMPowerSource`. So `ChassisTemperature.current()` is nil and that axis of
`ThermalMonitor` is silent, as on a desktop Mac; `exposure` and `thermalState`
are unaffected. Not fixed: no public replacement has been looked for. The two
capacities behind the battery health moved into `BatteryData` in the same
macOS; `SystemStats.battery()` now looks in both places.

### Non-negotiable safety rules

- **Always clamp the live boost to the current `maximum…ColorComponentValue`.**
  Never render above the OS-reported *current* headroom — that's the OS's
  thermal/power ceiling. Re-clamp whenever the value changes.
- Provide an instant kill path: disabling the app must tear down overlays and
  restore native brightness immediately. We change no persistent system state,
  so "quit == back to normal" must always hold.
- Never bypass thermal throttling. If the OS lowers headroom, follow it down.

## Verifying a brightness change actually works

Unit tests can't observe backlight. To verify boost behavior you must run the
app on real EDR-capable hardware and watch the display. When testing EDR output,
log `NSScreen.maximumExtendedDynamicRangeColorComponentValue` before/after and
confirm the clamp holds. A perceptual check (does the screen visibly brighten,
does disabling instantly restore it) is required before claiming it works.

## Beyond the boost: Extra Dim, Warmth, Options (2026-11-21; live since 2.1.6)

Added in one pass: **Extra Dim**, **Warmth**, **Options ▸** (Pause Boost on
Battery, Shortcut ⌃⌥⌘B, Launch at Login) and a one-time M5 Pro / M5 Max
notice. The smoke test of 2.1.6 read Extra Dim and Warmth back from the gamma
table and ran the shortcut and Launch at Login in the store build
(`testing.md`). That is a table read-out: no check by eye is on record.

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
- **Still unverified:** (1) whether a cached base table goes stale under Night
  Shift / True Tone while an adjustment is held for hours — the boost has
  always had this exposure, but the adjustments are held far longer; (2) slider
  look and alignment inside the menu.
- Launch at Login must stay off by default (Guideline 2.4.5(iii)). `swift run`
  cannot test it: not a bundle, `register()` throws.
- DEBUG: `MAXCANDELA_FORCE_BATTERY=1|0`, `MAXCANDELA_FORCE_CHIP="Apple M5 Max"`.

Second pass, same day. **Of these, and of Pause Boost on Battery above, only the
shortcut and its dialog are in a recorded smoke test.** The rating sheet, the
warmth schedule, the per-display boost and Boost Only In have unit tests but no
recorded run on hardware:

- **Rating prompt** (`ReviewPrompt`). Paying or trial customer (never
  expired — trial users were let in 2026-11-22, see below), ≥ 10
  boost switch-ons over ≥ 7 days, once per app version, never on a chip in
  `KnownIssues`, 3 s after the click. DEBUG logs instead of asking. Apple
  decides whether the system sheet actually appears; whether it shows at all
  for an `.accessory` app is untested. *(Widened 2026-12-13 with a tool-use
  route that reaches free users too — see `history.md`.)*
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

## BetterDisplay follow-ups (2026-11-22; live since 2.1.6)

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
