# The toolbox: tools, menu, Extra Dock

AI Usage and the widgets have files of their own. Heights, counts and
"unseen" remarks are true on the date they carry.

## The toolbox pivot (2026-11-21) — direction set by Daniel

Daniel's call: MaxCandela is a **menu-bar toolbox**; the brightness boost is
one feature among many. This section covers the first batch and the overhaul of
the same day. What is still undecided is at its end.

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
- **Clipboard** — fifteen text tools (`TextTransform`: case, trim, sort/dedupe
  lines, URL, Base64, JSON) that rewrite the clipboard on click, returning nil
  → beep rather than blanking it on invalid input. **History is opt-in, memory
  only, capped at 15, and skips `org.nspasteboard.ConcealedType/TransientType`**
  (password managers). Opt-in because of macOS pasteboard privacy
  (`NSPasteboard.accessBehavior`, 15.4+). No privacy prompt appeared on macOS
  26.6.2 (smoke test of 2.1.6).
- **Color Picker** — `NSColorSampler` (system loupe, no Screen Recording
  permission), copies `#RRGGBB`, keeps 8 recents with swatches.
- **System** — CPU (`host_statistics`, delta between 1 s samples), memory
  (active + wired + compressed), disk free, battery % / health / cycles
  (`AppleSmartBattery`, the entry `ChassisTemperature` already reads), uptime,
  local IP (click to copy). **No fans and no CPU temperature in the App
  Store build** — the sandbox refuses the SMC, even for reading (measured
  2026-12-22: `brightness.md`, "Thermal handling"). A build run from the repo
  has both rows and a fan slider (`SMCSensors`, `FanControl`, inside `#if
  SWIFT_PACKAGE`; how it works is in `brightness.md`), so do not put them
  in the site's or the store's text.
- **Researched and ruled out for the App Store build:** keyboard backlight /
  system brightness / DDC (private API), dark-mode toggle (Apple Events), lock
  screen and display-sleep-now (private), scheduled power events (DTS: not
  supported in the sandbox), auto-paste (Accessibility permission). Volume
  boost and hiding desktop icons were on this list until another way was found:
  Core Audio process taps (App Volume) and a wallpaper curtain (Desktop).

**Full overhaul, same day (Daniel: "change everything … to get users and be
competitive", prompted by Apple's PROLED XDR MacBook Pro).** Decisions 1, 3
and the site headline below were therefore *taken* — as defaults Daniel can
reverse, not as things he spelled out:

- **Tools free, display tools Pro.** The plain tools have no licence check (15
  are free today, counting Extra Dim). Among them **Generate** — UUID / password
  via `SecRandomCopyBytes` with rejection sampling / Unix time / ISO date /
  lorem — and **World Clock**, 20 fixed cities, "tomorrow / yesterday" suffix.
  Pro = boost + Warmth + the Pro tools (Extra Dim went free 2026-11-22).
  Paywall, licence line, welcome popover, site pricing and
  `docs/app-store-listing.md` all say so. Reversing it means gating
  `MenuBarController.tools` and rewriting all of those.
- **A single click opens the menu for new installs**; existing installs keep
  click-to-toggle (`resolveClickBehaviour`, keyed on the welcome-seen flag,
  must run before the welcome sets it). Options ▸ "Clicking the Icon Toggles
  the Boost" flips it. The App Review dead-end (no-headroom Mac) is now
  impossible by default rather than by special case.
- **Site is toolbox-first**: `<h1>` "29 Mac tools. One menu-bar icon." This
  **gives up the home page's brightness-keyword headline on purpose**;
  `/how-it-works/` and the display section's `<h2>`s still carry that query.
- **PROLED XDR (tandem OLED, 1,000 nits sustained / 2,000 peak per Apple's
  paper) is untested** and the site says so, alongside the M5 Pro / M5 Max
  caveat. Do not write "2021 or later" as if it covered every newer model.

**Pro tools pack (same day; Daniel: users won't pay for ten small features).**
Pro = the display tools + tools that each stand in for a paid app. What has
been run on real hardware is in `testing.md`.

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
  whose length goes to 10,000). No permission. Works on macOS 26 (collapse
  stretches the divider to 5,002 pt); hidden on 27+ when sandboxed, see below.
- **Window Snapping** — Accessibility API, prompt on first snap, ⌃⌥ arrows /
  ↩ / C opt-in. **Hidden in every sandboxed build, so not in the App Store app**
  (see below). Never run: the dev binary has no AX grant. Size→position→size
  ordering is the usual fix for clamped moves; unverified here.
- **Copy Text from Screen** — `RegionSelectionWindow` overlay →
  `SCScreenshotManager.captureImage` (CGWindowListCreateImage is gone from the
  macOS 15 SDK) → `VNRecognizeTextRequest`. Screen Recording permission.
  Read a test card exactly in the 2.1.6 build; a second display is untested.
- **Clipboard manager** — `ClipboardHistory` grew pins, search and a capacity
  argument (15 free / 200 Pro; pins are never evicted); `ClipboardPanel` on
  ⌃⌥⌘V; "Remember After Quit" writes
  `Application Support/MaxCandela/clipboard-history.json` and turning it (or
  history) off deletes the file. It **copies, it does not paste** — pasting
  into the front app needs Accessibility.
- **Shortcuts** — typed names, run via `shortcuts://run-shortcut?name=`. No
  public way to list a user's shortcuts from the sandbox.
- **Next Meeting** — EventKit. Added the
  `com.apple.security.personal-information.calendars` entitlement and
  `NSCalendarsFullAccessUsageDescription`. **Inert under `swift run`** by
  design: macOS kills a process that requests Calendar access without the
  usage key, and a bare binary has no Info.plist. Test in `dist/`.
- **Sound** (free) — CoreAudio HAL: default output/input, mic mute. The mute
  write works in the sandbox (2.1.6, read back via CoreAudio).
- The last three clipboard text tools: SHA-256, MD5, Decode JWT (signature not
  verified — it says so).
- The site, `/privacy` and the listing describe every tool. **If one fails its
  hardware check, cut its card** rather than ship the claim.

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

## The menu stays open, and swap (2026-12-26) — not in a build yet

Daniel: "when ever I click on it I want to see and do more but it close every
click", and "the ram show the swaped ram aswell if choosen".

- **Rows that switch, choose, start or copy leave the menu open**; Esc, the ☀️
  or a click elsewhere closes it. A row that copies reads "Copied" for a moment.
- **Rows that open something still close it**: a window, a dialog, a permission
  prompt, another app, a website. An open menu takes the clicks and keys such a
  thing needs. Menu Layout closes too, because it rebuilds the whole menu.
- **How:** AppKit has no setting for it. `MenuApplication` overrides
  `nextEvent` and keeps the click on a row marked `.stayingOpen()` from the
  menu (`StayOpenMenu`). The rows stay plain `NSMenuItem`s. If a macOS reads
  menu events another way, the rows close the menu again, as they used to.
- **A marked row has to update its menu in place.** It used to be enough to
  redraw on the next opening. `removeAllItems()` on a menu that is on screen
  takes the open submenu with it, so change only the rows that differ. That is
  why Cancel Timer and Keep Awake's off row are always listed, greyed when idle.
- **A marked row that sometimes needs a dialog** (the paywall) goes through
  `StayOpenMenu.closeFirst(then:)`.
- **The row is found by the click's position, not by the highlight**, which is a
  moment behind when rows have just moved.
- **AppKit doesn't widen an open menu for its first tick**: the longest row lost
  its middle. `makeRoom(in:)` sets `minimumWidth` until the menu closes.
- **AppKit greys a row out by its action only as the menu opens.** A row that
  gets its action later has to set `isEnabled` too: Currency's first rate took
  over the row of "Getting the rates…" and stayed grey (Daniel, 2026-12-26).
- Setting `attributedTitle` also overwrites `title`; `flash` puts it back. Some
  rows copy their own title, so without that a second click copied "Copied".
- **Swap Used** is a System row and a choice in Show in Menu Bar ("RAM 75%  SWAP
  13.5 GB"), from `sysctlbyname("vm.swapusage")`. Zero reads "none".

## Currency (2026-12-26) — not in a build yet

Daniel: "can we do like a currency on here as well?" The 30th tool, free, next to
Generate. "1 USD = 1,334.75 KRW", one row per chosen currency; a click copies the
figure. Amount (1 to 1,000,000, or the amount on the clipboard), From, To, and
Show in Menu Bar (the first currency, always for 1: "USD/KRW 1,334.75").

- **Rates:** the European Central Bank's daily euro reference rates, 30
  currencies with the euro, one 1.5 KB file, no key. New at about 16:00 CET on
  working days, so a weekend shows Friday's; the last row says which day.
- **The ECB's terms** (read 2026-12-26, partly through a summary: read them again
  before a release): free to reproduce if accurate, the ECB is named and a change
  is stated, hence "Based on ECB Rates of Dec 24"; whoever sells the figures must
  tell buyers they are free on its site, which is **why the tool is not Pro**.
  "For information purposes only": keep that in the tooltip.
- **It contacts the ECB only when its submenu is opened, a rate is pinned or a
  Currency widget is placed** (`widgets.md`), at most once an hour, and not again once the day's rates are in. Nothing about the
  user or the amount is sent. The last rates are kept for a Mac that is offline.
- **The clipboard is read only on a click.** `MoneyText` refuses anything that
  isn't clearly one amount ("3 million", a date) with a beep.

## Ten more tools (2026-11-22; live since 2.1.6)

From the research in `reports/Menu bar tools to add next.md` (ranked list,
sources, and the "don't build" list with reasons). Smoke-tested in the store
build 2026-12-13/14 (`testing.md`). **Still never run:** running a shortcut,
connecting a Bluetooth device, the Breaks reminder panel.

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
| App Volume (per-app 0–200%) | Pro | `AppVolume*`, `ProcessTap` | `device.audio-input` + `NSAudioCaptureUsageDescription`; Core Audio process taps, macOS 14.2+ (`isSupported` hides it below). Runs in the sandboxed store build; loudness never measured (below) |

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
    Window Snapping gone, Hide Menu Bar Icons present.
- **Dim Background Windows works without Screen Recording on macOS 26**
  (measured 2026-11-22, macOS 26.6.2): a sandboxed probe app with no Screen
  Recording grant got PID, layer, bounds and owner name for every other
  app's window (window *titles*: 1 of 7). macOS 27 untested.
- **App Volume:** in the 2.1.6 store build the tap's IO starts and stops with
  playback, without errors; the loudness itself was never measured. To measure:
  `scripts/spikes/tapspike/run-sandboxed.sh list` to find a PLAYING pid,
  then `… <pid> 150 15` (+7 dB for 15 s). Its header lists every check.
- **Menu Layout is a user choice** (Options ▸ Menu Layout, `MenuLayout` in
  `MenuGroups.swift`). **"All Tools in One List" is the default** (Daniel's
  call, 2026-11-22, over the recommendation): 1,069 pt since the widgets row —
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
- **Still console-side:** the App Store **privacy label** needs the new data
  types reviewed, and the localized listings need a fluent reader.
- **Search Tools… (2026-12-13)** — first row of the Tools section in both
  layouts (⌘F in the open menu), plus opt-in ⌃⌥⌘Space (Options ▸ "Shortcut
  ⌃⌥⌘Space Opens Search Tools", off by default like every global chord).
  Additive: the menu itself is unchanged except that row. The index is the
  menu, so a new tool row is searchable with no extra work. `showMenu()`'s
  per-open refresh is now `prepareMenuForOpening()`, shared with the panel.
  Every captured picture follows the flat menu's height (1,069 pt today): see
  "App Store screenshots" in `release.md`.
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

## Extra Dock (2026-12-14) — in 2.1.12 (32); smoke-tested on the sandboxed test copy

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
  entry.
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
- In the 2.1.12 listing (29 tools, 15 free) and the store screenshots
  (7-extra-dock.png, from screenshot mode's `presentForScreenshot`: Apple's
  apps, two folders and the site, in memory only). On the site since the 29/15
  update (Pro list, pricing, FAQ, `/privacy`).

- **Fixes of 2026-12-18 (ship in 2.1.12):**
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
