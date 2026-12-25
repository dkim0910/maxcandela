# DEBUG flags and smoke tests

## DEBUG-only preview flags (macOS)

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
| `MAXCANDELA_FORCE_THERMAL=nominal\|fair\|serious\|critical swift run MaxCandela` | Force an OS thermal state (eases/cuts the boost, speeds up the fans). As a user default of the same name it can be changed while the app runs: `defaults write com.maxcandela.MaxCandela.local MAXCANDELA_FORCE_THERMAL serious`, then the boost off and on for the fans; `defaults delete` it afterwards |
| `MAXCANDELA_FORCE_TEMP=43.5 swift run MaxCandela` | Fake the chassis thermometer → walk the ease/protect ladder without cooking the Mac |
| `MAXCANDELA_FORCE_NO_HEADROOM=1 swift run MaxCandela` | Pretend no display has EDR headroom → preview the "no boost available" alert (what App Review saw on a MacBook Air) |
| `MAXCANDELA_OPEN_MENU=1 swift run MaxCandela` | Opens the menu by itself 2 s after launch, so its layout can be captured without a click |
| `MAXCANDELA_GOOGLE_CLIENT_ID=….apps.googleusercontent.com swift run MaxCandela` | Offer Gemini under AI Usage ▸ Link an Account in a debug run (a bare binary has no Info.plist to read `GoogleOAuthClientID` from) |
| `MAXCANDELA_WIDGET_DIR=/some/folder swift run MaxCandela` | Write the widgets' files (timer.json, world-clock.json, ai-usage.json, switches.json, system.json, fans.json) into that folder, so what the app hands its widgets can be read without an Xcode build. Such a run also takes Switches presses, under a name of its own: `scripts/smoke/widget-press.swift` with `com.maxcandela.MaxCandela.dev.widget.press` (run 2026-12-20 under its first name, `….widget.switch`; the test copy's name does not reach it) |
| `MAXCANDELA_WIDGET_SAMPLE=1` | The AI Usage widget gets the gallery's sample accounts; the tool's own figures are kept out of it (`scripts/smoke/widget-test-copy.sh --launch` sets it) |
| `MAXCANDELA_FORCE_WIDGETS=1 swift run MaxCandela` | Say the build has widgets: shows "Add Desktop Widgets…" under Search Tools and the welcome's widgets sentence. A bare run has no widget extension, so without it both are absent. `scripts/make-app-screenshots.sh` sets it, so the menu captures match the App Store build |
| `MAXCANDELA_RC_API_KEY=appl_… swift run MaxCandela` | Turn RevenueCat on in a debug run. Off otherwise — dev launches must not count as customers, and a bare binary has no Info.plist to read the key from. SDK output goes to the unified log, not stderr: `log show --last 5m --predicate 'subsystem CONTAINS "revenuecat"'` |
| `MAXCANDELA_FORCE_BATTERY=1\|0` | Fake the power source → Pause Boost on Battery |
| `MAXCANDELA_FORCE_CHIP="Apple M5 Max"` | Preview the M5 Pro / M5 Max notice |
| `MAXCANDELA_MENU_LAYOUT=flat\|grouped` | Override Options ▸ Menu Layout |
| `MAXCANDELA_FAST_TIME=60` | Focus and Breaks run 60× fast |
| `MAXCANDELA_FORCE_NO_WINDOW_BOUNDS=1` | Dim Background Windows without window bounds (its fail-safe path) |
| `MAXCANDELA_SHOT=main\|<ToolTypeName>\|group:time` | Screenshot mode: opaque backdrop, one real menu, then quits. Writes the menu's rectangle to `MAXCANDELA_SHOT_OUT`; `MAXCANDELA_SHOT_RELAYOUT=1` re-lays the menu out first. Used by `scripts/make-app-screenshots.sh` |
| `MAXCANDELA_SHOT=film` | The App Store preview's scripted visit (`PreviewFilm.swift`): covers the screen with `MAXCANDELA_FILM_DESKTOP`, waits for the file `MAXCANDELA_SHOT_OUT`, then moves the real pointer and clicks for 24 s. Run it with `scripts/make-app-preview.sh` |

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

### `FORCE_TRIAL=expired` vs `FORCE_PAYWALL=1` — they are not the same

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

## The menu that stays open (2026-12-26, macOS 27.3.1)

463 unit tests pass (with Currency's). The debug binary was driven with mouse and key events
posted inside its own process, **not with a real mouse**.

**Stayed open and updated on screen:** System (Swap Used and Uptime copy, three
pins, Show Local IP) · Timer start and cancel · Focus start, skip, stop · World
Clock cities · Calendar week numbers · Clipboard UPPERCASE and Keep History ·
Generate UUID · Warmth Schedule hours · Boost Only In · Pause Boost on Battery ·
Extra Dock (Vertical, Hide at the Screen Edge, Icon Size). Return runs a row.
**Closed it:** Esc, the ☀️, Search Tools…, and the trial-over and
no-boost dialogs, which then opened. `vm.swapusage` reads under macOS's
`system.sb` sandbox rules.

**Currency**, on its own in a small test app, under the 14 and the 27 SDK: rates
arrived with the menu open, the pin kept it open, offline says so.

**In a sandboxed Xcode copy** (`widget-test-copy.sh`, SDK 27.2): the menu opens
with its icons and Currency, and the ECB's rates arrive (started with
`--args -com.maxcandela.currency.pinned YES`: one request, status 200; a start
without it: none). Its rows were not pressed: on a full menu bar macOS keeps the
copy's icon off screen, and then `mcax` says "no status item".

**Not run:** a real mouse or trackpad; macOS 15 and 26; the Release build
itself; the boost switched on with the menu open; Sound, App Volume, Bluetooth, AI Usage, File
Shelf, Window Snapping and Shortcuts rows.

**Repo builds and store builds draw menus differently on macOS 27.** SwiftPM links
against the 14 SDK, Xcode against 27, and there AppKit hides the rows' icons
unless `preferredImageVisibility` is `.visible`. Since 2.1.16 every row with an
image asks for that (`NSMenuItem.showingImage()`, behind `#if compiler(>=6.4)`
because the property is new in Xcode 27); a new row that sets `image` itself must
call it too. Judge a menu's look in an Xcode build.

**macOS closes any open menu when another app starts**, a plain `NSMenu` too, so
a run that ends early is not always a fault: look at what else was launched. A
bare copy of the binary needs `MaxCandela_MaxCandela.bundle` beside it, or the
first dialog crashes.

## Smoke test of 2.1.14 (34) (2026-12-23, macOS 27.3.1)

Run on the sandboxed test copy (`scripts/smoke/widget-test-copy.sh`, Xcode Debug
of the tree that was archived as build 34), M1 Pro 16″. The first full run on
macOS 27. 430 unit tests pass.

**Works:** the "left" figure (headroom 1.2 with the menu open: no figure with
the boost off, a figure with it on) · all 15 clipboard transforms · clipboard
history (newest first, a row copies) · Generate, QR decoded back · Scratchpad ·
Color Picker (loupe, a click copies the hex) · Keep Awake (assertion on and
off) · Timer · Focus (run, pause holds, phase change at 60×, stop) · **Breaks'
reminder panel, run for the first time** (appears on time, Snooze brings it
back, Skip closes it) · World Clock cities · Calendar date and System CPU in the
menu bar · mic mute through CoreAudio · Desktop curtain and notch band · Dim
Background Windows · Extra Dock, also vertical · File Shelf panel · Search Tools
· Shortcuts' name dialog · App Volume lists a playing process · both menu
layouts · boost 1.8779 and back to 1.0000, from the menu, ⌃⌥⌘B and the Switches
widget's messages · a saved boost returning after a restart · Extra Dim (0.8392
at 40%) and Warmth · quitting with Extra Dim at full → 1.0000 · trial ended: the
offer opens, Pro stays off, free tools and Extra Dim work · heat: 1.8779 nominal,
1.5166 serious, 0.9035 critical (= the designed 80% dim) · the no-headroom alert
· every widget drawn by `render-widgets.sh`.

**Not run:** Screenshot, Copy Text, Scan QR, Next Meeting and Bluetooth (the test
copy has no permission; run on 2.1.6), a linked AI account, a click on
a placed widget, running a shortcut, Launch at Login, buying or restoring.

**macOS 27 hides the ☀️ when the menu bar is full.** With a countdown, the date or
a CPU figure beside it, the item no longer fitted next to the notch on this Mac
and macOS moved it behind its own `«` button; it comes back when the text goes.

**Traps for the next run:** while the item is behind `«` it has no Accessibility
element, so `mcax` says "no status item" and presses nothing: click `«` first. A
fresh launch says "no menu" until the menu was opened once. An alert left open
disables every row. Marks a tool redraws on open read stale until the menu is
opened. The dimmer does nothing while the front app has no window.
`MAXCANDELA_FORCE_NO_HEADROOM` fakes `canBoost()` only: a saved boost still
returns, so switch it off first.

## Smoke test of the 2.1.9 source (2026-12-14)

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

## Smoke test of 2.1.6 — the live store build (2026-12-13)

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
