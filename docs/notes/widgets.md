# Widgets — first ship with 2.1.16 (36), in review

**Six widgets.** The first four (AI Usage, Timer & Focus, World Clock, System)
are from 2026-12-19. Switches, its icons-only version, and the buttons on
Timer & Focus, System and AI Usage came on 2026-12-20: "The Switches widget"
and "Buttons on the other widgets", at the end. The part before those two
describes the first four as first built, without buttons.

Daniel: "lets now add widgets … show me when done". He named "the new claude
widgets"; those are Home Screen widgets that live in the Claude app on a
phone and can't be put into a Mac app, so he was asked and chose **Mac
widgets** (desktop / Notification Center, WidgetKit) for **all four**: AI
Usage, System, World Clock, Timer and Focus. All four tools are free, so the
widgets have no licence check.

- **The first four, all in one extension** (`WidgetExtension/`, bundle ID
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
  now also kept in a file in the group container (on the Mac only).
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
- **Still not verified:** a click on a placed widget, other than Timer &
  Focus's start and cancel (only the link it sends was tried); a Timer & Focus widget placed while a countdown runs,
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
- **Ships in 2.1.16 (36)**, in review since 2026-12-26 (made for 2.1.12). The App ID and profile
  for `com.maxcandela.MaxCandela.Widgets` were created by Daniel's first upload.
  `/privacy`, `/support`, the home page (`#widgets`), the App Review notes, the
  eighth store screenshot and all seven listing texts cover the widgets.
  `scripts/bundle-macos.sh` builds no extension, so a `dist/` app has no widgets
  (an ad hoc program that merely claims the group still launches — checked with
  a bare tool).

## Currency (2026-12-26) — in 2.1.16 (36)

Daniel: "Let's make a widget out of it for the currency." Small and medium, the
first four currencies ticked under Currency ▸ To, for the amount chosen there.

- **The app does everything**: it fetches the rates, writes the figures as text
  into currency.json (`CurrencyTool.widgetData`) and asks for a new picture. The
  extension opens no connection and does no arithmetic.
- **A placed Currency widget counts as use of the tool**: the app then looks for
  new rates once an hour, as it does for a pinned rate (`followUse`).
  `WidgetFeed.observePlacement` replaced the single `onPlacementChange` closure,
  which AI Usage already held.
- The ECB is named in both sizes ("Based on ECB, Dec 24"): its terms ask for it.
- **Verified:** 463 tests; every state in the renderer's `currency-dark.png` and
  `currency-light.png`; the Release Xcode build has it. **Not verified:** a placed
  one. In the
  store's widget picture (`showcase`) it took the place of Switches (Icons Only).

## Fans, the large System widget, Show Local IP (2026-12-23) — in 2.1.16 (36), without the fans

Daniel: "make it so that all the system stuff is pin able and in the
[widgets] … so that it can be controled like fan speed", then "for the local
ip lets add a toggle to hide it", then "let's start with hiding, and then
let's make the user toggle so it can show all the time or off all the time".

- **Pins:** every row of the System menu is in Show in Menu Bar (added: Battery
  Health, Uptime, Local IP; in repo builds CPU Temperature and Fan Speed).
- **System, large size:** the four rings, then every other row of the menu
  (`SystemWidgetFigures.rows`). All builds. Swap Used, added to the menu and
  its pins on 2026-12-26, is not in the widget.
- **Show Local IP** (System menu), **off until switched on**, for updaters
  too (2.1.14 and older always show the address): one switch for the menu, the
  menu bar and the widget. A pin for it is kept while it is off. The widget is
  told through system.json, the only thing the app writes for System in a store
  build; with no file, or an older one, it shows no address.
- **Fans widget** (small: Auto / 50% / Max; medium: Auto / 25 / 50 / 75 / Max)
  and the same buttons in the large System widget. **Repo builds only.** The
  fan code is only in the SwiftPM app and widgets only come from Xcode, so
  `scripts/local-app.sh` builds each and puts them together as "MaxCandela
  Local": not sandboxed, DEBUG (Pro unlocked), its own bundle ID
  (`com.maxcandela.MaxCandela.local`), settings and app group.
  - The extension gets `-D MAXCANDELA_FANS`; the shared code has it under
    `SWIFT_PACKAGE || MAXCANDELA_FANS`. Built **by target, not scheme**: the
    scheme builds Xcode's app too, which does not compile with the flag.
    That is a useful guard, leave it.
  - A widget has no slider (buttons and toggles only), hence the presets.
  - The first press above Auto in a run asks for the administrator password,
    after the widget has its answer ("Waiting for password"); Auto while it
    is asked for takes the question away. Nothing is remembered.
  - The app reads the fans every minute while a Fans or System widget is
    placed and writes fans.json; the widgets look every 15 minutes, after a
    press, and about 10 s after a change, when the fans have got there. A
    file older than 5 minutes lights no button: the app may have crashed.
  - While the boost is on Auto stays lit and the line reads "Boost: macOS +
    5%", or "Boost: full speed" (`brightness.md`, "More fan while the boost is
    on").
  - Two copies of the app can both hold the fans. Run one.
- **Verified:** 440 tests; every state in the renderer's `fans-dark.png` and
  `fans-light.png`; a Release Xcode build has no fan strings in the app or the
  extension (checked against strings that must be there: short ones never
  show up, Swift inlines them). On MaxCandela Local, writing to a stand-in
  folder: real speeds and temperatures in fans.json, Refresh and Auto from the
  shell answered, 101% ignored, a quit writes "not running". An ad hoc
  sandboxed tool can read the local IP, battery health, cycles and uptime.
- **Smoke test (2026-12-23), presses sent from the shell to MaxCandela Local:**
  50%, Max and Auto move the fans (read from the SMC); the six switches on and
  off, each checked outside the app; timer, focus and refresh presses answered
  on a bare debug copy, 999 minutes and 101% refused. The System menu was
  captured with the address shown and hidden (the switch was still called
  Hide Local IP): the row and its divider go.
- **Not verified:** any of these widgets placed and clicked by hand; the pinned
  text in the menu bar as macOS draws it. This shell may not read the copy's
  group container (macOS refuses), so use `MAXCANDELA_WIDGET_DIR`.

**A dialog used to deafen the widgets (found and fixed 2026-12-23; 2.1.14 has
the bug).** The first Extra Dock press shows the first-use note, and until its
OK was clicked no press on any widget was heard, Boost off included; they all
ran once it closed. `runModal()` had been called from a block on
`DispatchQueue.main`, and that queue (every main-actor task too) stands still
until such a block returns. Now the board opens what follows a press from the
run loop, and the note comes from a timer.
`testAPressIsHeardWhileADialogIsUp` guards the board. **Still opened inside a
task, so still deaf while up:** the paywall and the M5 notice after a click on
"Turn Boost On", the two purchase alerts, and AI Usage's failed-link alert.

## Status

- **The app says its widgets exist (2026-12-20) — in 2.1.12 (32).** In a
  build that has the extension (`WidgetHelp.isAvailable`): the row **"Add
  Desktop Widgets…"** under Search Tools in both layouts, whose dialog
  gives Apple's steps, and one sentence in the first-run welcome pointing
  at it. People who update never see the welcome again and there is no
  what's-new notice, so the row is what reaches them. Seen on the debug
  build (`MAXCANDELA_FORCE_WIDGETS=1`); not run in a signed build with the
  real extension.
- **Desktop widgets (2026-12-19) — in 2.1.16 (36), in review. Open: the
  clicks nobody has made on a placed widget, listed under "Widgets".**
  AI Usage, Timer & Focus, World Clock and System as WidgetKit widgets;
  one new entitlement (app group). Placed from the test copy and seen
  2026-12-20; the layouts were redone that day to fill their frames.
  Details and the seen / not verified lists under "Widgets". **Switches, a fifth widget with tiles that turn
  tools on and off, was added 2026-12-20**, and an icons-only version
  of it as a sixth: both work from the shell on the test copy, neither
  has been pressed as a placed widget ("The Switches widget"). The
  same day Timer & Focus got start / cancel / pause / skip / stop
  buttons, and System and AI Usage a refresh button ("Buttons on the
  other widgets"): Daniel clicked Timer & Focus on placed widgets
  (works; the 5 s lag he reported is fixed), the rest were pressed
  from the shell only. The test copy was removed 2026-12-20 (see "Widgets").
