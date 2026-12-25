# Building, uploading, versions

The store texts are in `docs/app-store-listing.md`, the review replies in
`docs/app-review-reply.md`.

## Where each version stands (2026-12-26)

Several different things, easy to confuse — check them all before assuming a
fix is missing. Every upload needs a higher build number.

| Where | Version | Note |
|---|---|---|
| This repo | 2.1.16 (36) | set 2026-12-26; archived, checked, uploaded, in review |
| App Store Connect | 2.1.6 (26) "Ready for Distribution"; V2.1.16+36 "Waiting for Review" with build 2.1.16 (36), submitted 2026-12-26 5:36 AM with the App Store video (the same record that was V2.1.15+35, V2.1.14+34 and V2.1.12+32); builds 27, 28, 29 and 31 to 35 unused; a wrongly numbered 2.1.9 (30), never to be attached | 2.1.6 shown as "V 2.1.6+26"; builds 21, 22 and 25 unused |
| `/Applications/MaxCandela.app` | 2.1.6 (26) | store install, checked 2026-12-22 |
| App Store (live) | 2.1.6 | since 2026-12-08 — the toolbox release, 27 tools (iTunes lookup, 2026-12-22) |

**A fix you can't see is usually a build older than the fix** — confirm
with `defaults read /Applications/MaxCandela.app/Contents/Info
CFBundleShortVersionString`, and `strings …/MacOS/MaxCandela | grep <a
literal from the change>` to prove whether the code is even in there.

## Upload from the command line

```bash
# App Store upload (from apps/macos/) — bump MARKETING_VERSION +
# CURRENT_PROJECT_VERSION in project.yml AND CFBundleShortVersionString +
# CFBundleVersion in Resources/Info.plist first (they must match; Apple wants
# a new version string once the previous one has shipped, not just a new build).
# In App Store Connect name the version "V<version>+<build>" ("V2.1.9+29") —
# Daniel's naming, on purpose; the store shows it verbatim.
# The version moves WITH the build: 2.1.15 is 35, 2.1.16 is 36, so next is 2.1.17 (37).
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

## App Store build (Xcode project via XcodeGen)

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

The CLI path (`scripts/bundle-macos.sh --pkg`) still exists, but **do not upload
what it makes**: it builds with SwiftPM, so it has the SMC code that `#if
SWIFT_PACKAGE` keeps out of the Xcode build (`SMCSensors`, `SMCConnection`, `FanControl`, `FanHelper`), and no widgets.

## Submitting to the App Store (Xcode Archive — like iOS)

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

## The command-line bundler

Packaging: `scripts/bundle-macos.sh` builds a universal release binary,
generates the icon (`scripts/make-icon.swift`), assembles `dist/MaxCandela.app`
with `Resources/Info.plist` (LSUIElement) + sandbox entitlements, codesigns
(ad-hoc by default; `SIGN_IDENTITY`/`INSTALLER_IDENTITY` + `--pkg` for App
Store upload). App Store Connect steps are listed at the top of that script.

## App Store screenshots

**Re-made 2026-12-23, the first set on macOS 27.** Three things in the scripts
came from that; keep them. Menu windows there include a 75 pt transparent border,
which covered the neighbouring menus until `scripts/trim-menu-shot.swift` cut it
off. The sandboxed build hides Hide Menu Bar Icons on macOS 27, so the captures
pass `-com.maxcandela.menuBarHiderOn27 YES` to show all 29 tools. The widgets'
fixed moment must be in the future, or the countdowns read 0:00: it is now
always tomorrow. `make-app-screenshots.sh main` re-takes one menu.

**A ninth, 9-system, since 2026-12-23 (for 2.1.15):** the System menu, its list of
pins and the two bigger System widgets. `SystemTool.menuForScreenshot` fills the
menu with the widget's sample figures, so no picture shows this Mac's own, and
the sandbox flag of the captures keeps the CPU temperature and the fans out.
The same menu and widget are on the home page (`#system`). A menu that did not
close left the backdrop on the screen for over a minute that day: `exit()` was
queued behind the open menu. It no longer is, and the script ends any capture
after 15 s. The widgets picture changes with the day it is drawn ("resets Sun");
if nothing else in it did, keep the old file.

**App Store screenshots (2026-11-21; new set 2026-11-22; seven since
2026-12-14; eight since 2026-12-20, nine since 2026-12-23).** `scripts/make-app-screenshots.sh`
regenerates all nine into `assets/screenshots/store/` (2880×1800, opaque PNG):
toolbox, calendar, focus/breaks, clipboard, present (desktop/keep
awake/dimmer), generate/clocks, extra dock (its menu plus the dock itself,
raised to the menus' level), widgets. **The widgets shot is drawn, not
captured**: the script runs `scripts/smoke/render-widgets.sh`, whose
`showcase.png` (six of the seven widgets, from the extension's own view code and
its sample figures, nothing behind them) becomes `raw/Widgets.png`; the
composer takes it as a `drawn` layer, which skips the backdrop check.
`WIDGET_SHOT_TIME` (ISO 8601) and `TZ` fix the moment and the zone, so the
World Clock does not tell where or when the picture was made. The showcase
uses the **medium** World Clock: the small one cut "yesterday" to
"yester…" (fixed in 2.1.12). The same
`raw/Widgets.png` is the picture in the home page's `#widgets` section
(`optimize-web-images.sh` → `public/widgets-{1x,2x}.webp`, 704×524 CSS px;
`WIDGETS_WIDTH/HEIGHT` in `app/page.tsx`). **A version that waits for
review has its screenshots locked** (seen 2026-12-20: no file field, the
drop zone's button disabled; the text fields stay editable). To add
8-widgets.png, V2.1.11+31 was taken out of review, the screenshot uploaded
(8 of 10) and the version submitted again, the same day, on Daniel's word
("ok add it in apple", knowing it goes to the back of the queue). The full menu (1,069 pt since the widgets row)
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

## App Store preview (the video)

Made 2026-12-26 for 2.1.16 and submitted with it. Apple's rules for a Mac preview, read that day: 15 to 30 seconds, 1920×1080
landscape, H.264 High up to level 4.0, 30 fps, 10–12 Mbps, stereo AAC 256 kbps,
up to three per language. **Only screen captures of the app** (Guideline 2.3.4),
with captions and narration allowed; no prices, and in-app purchases must be
named. So the website film, which is drawn, can't be used, and neither can the
widgets picture. A preview plays muted by itself and always sits before the
screenshots; its default poster is the frame at 5 seconds. Like a screenshot, it
can't be added while a version waits for review.

- `scripts/make-app-preview.sh` films the real app: `PreviewFilm.swift` moves the
  real pointer on a fixed timeline over a plain desktop, `screencapture` records.
  It takes the screen and the mouse for about 35 seconds and refuses to start
  while the Mac is in use. It runs from a copy named `MaxCandelaFilm`, so no
  setting of the real app is read or changed, and nothing it clicks copies.
- **`screencapture -V` ignores an interrupt**: two takes went on recording the real
  desktop after the app had quit. The length is now fixed to end while the
  screen is still covered, and a take where the app quit first is deleted.
- Captions, music and narration are added in the maintainer's "MaxCandela website
  video" folder (`source/make_preview.sh`); the click times and `plan_preview.py`
  there belong together.
- **Kept under 10 MB**, the limit of the browser tool that uploads it: 4.4 MB at
  about 1 Mbps, far below Apple's 10–12 Mbps target, because the picture is dark
  and mostly still (SSIM 0.999 against the 16 MB version).
- Uploading it: App Previews and Screenshots → Upload, the same field as the
  screenshots. It saves by itself and goes in front of them. Apple then processes
  it ("This file has been uploaded and is processing"), up to 24 hours by its help
  page; this one took under half an hour. Whether a version can be submitted
  meanwhile is not documented, so it was submitted afterwards. English
  is the only language on the version page, so one video serves every country.

## Codes

- **Reviewer copies are offer codes now (2026-12-04).** Apple ended promo
  codes for In-App Purchases on 2026-03-26 (developer.apple.com/news/?id=gf6mgrs6);
  offer codes cover every purchase type. App Store Connect → In-App
  Purchases → MaxCandela Pro Lifetime → Offer Codes → one-time-use codes
  (expiry at most 6 months), redeemed by their URL or in the App Store.
  **500 made** (offer "MaxCandela_Lifetime_Promo", expires January 1,
  2027); Daniel redeemed one as a test. That offer covers only the US,
  Japan and South Korea, and an offer cannot be edited once made; the
  "ProductHunt_Launch" offer covers all 175 countries: 500 codes made
  2026-12-22, expiring January 31, 2027 (500 is the smallest batch); the first
  five in the file are in the Product Hunt comment. The CSV is in Daniel's
  Downloads folder.
  Never put a code in this repo: it is public.
- *(Superseded 2026-12-04 by the entry above: Apple no longer makes promo codes
  for in-app purchases.)* Promo codes, the practical version (2026-07-28). **App-level promo codes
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

## RevenueCat error 7934

- **RevenueCat rejected the store receipt — fixed in 2.1.7, which never
  shipped; the fix reaches users in 2.1.12 — verify after that release.** The live 2.1.6 logged "There was an unknown backend error.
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
  Lifetime and Monthly packages. **After 2.1.12 is installed from the
  store:** `log show --last 1h --predicate 'process == "MaxCandela" AND
  eventMessage CONTAINS "7934"'` should go quiet, and the dev Mac's
  customer (`46E8…`) should show the Lifetime purchase. Optional, more
  robust: App Store Server Notifications → RevenueCat (reveal the URL
  under the app's settings in RevenueCat, paste it into App Store
  Connect → App Information → Production Server URL, then switch on
  "Track new purchases from server-to-server notifications").

## Version history

- **2.1.16 (36)** — archived 2026-12-26 (`build/MaxCandela-2.1.16-36.xcarchive`)
  and uploaded the same day, **submitted at 4:30 AM** (Daniel: "Deploy the new
  version. Attach it to the release"), in place of 2.1.15 (35), which had waited
  since December 23. All four texts, the nine screenshots and the build were read
  back after a reload; the three purchase texts were added again. Over 35: the menu stays open, Swap Used, Currency (30th tool,
  free) and its widget, and the menu's icons on macOS 27, which hides them in an
  app built with its SDK (`testing.md`). Archive checked: version in app and
  widgets, both keys, universal, signature, the same seven entitlements, no
  `SMCSensors` or `FanControl` (both are found in MaxCandela Local). **Search a
  binary for type names or long texts**: Swift keeps texts of up to 15 bytes out
  of reach of `grep`, so "Swap Used" and "AppleSMC" read 0 either way. 463 tests.
  The Release build itself was not run; a sandboxed Debug copy was. Eight of the
  nine screenshots changed (all but 7), all nine must be in the new record.
  **Taken out and submitted again at 5:36 AM the same day** to add the App Store
  video (Daniel asked for it): same build and texts, and the three purchase texts
  added again.

- **2.1.15 (35)** — archived (`build/MaxCandela-2.1.15-35.xcarchive`), uploaded and
  **submitted 2026-12-23 at 2:32 PM** (Daniel: "cancel the old one and then
  resubmit this new version"), in place of 2.1.14 (34), which had waited twelve
  hours. Over 34, for store users: every System figure can be pinned, a large
  System widget, Show Local IP (off until switched on, for updaters too), battery
  health on macOS 27.3, and widget presses heard while a dialog is up. Archive
  checked like build 34 (no fan texts in the app or the extension, looked for by
  their long strings); 440 tests. **The Release build itself was not run**: the
  hardware tests were on MaxCandela Local. Submitted as the same four items; the
  three purchase texts had dropped out again and were added back.
  - **Order that keeps a version in the queue as long as possible:** upload, wait
    until TestFlight says "Ready to Submit" (about 3 minutes), and only then
    remove the old version from review.
  - The page's text fields ignore a value set by the browser tool's form filling.
    Set it with the element's own setter plus an `input` event, then compare what
    is stored after a reload with this repo's text.
- **2.1.14 (34)** — never shipped, replaced by 2.1.15 (35) twelve hours after it
  was submitted. Archived 2026-12-23 (`build/MaxCandela-2.1.14-34.xcarchive`,
  checked like build 33: version in app and widgets, both keys, universal,
  signature, seven entitlements, no fan or SMC strings) and uploaded that night. Over
  2.1.13 it has one change for store users: no "left" figure beside Turn Boost
  On on macOS 27 while the boost is off (next entry). Smoke-tested the same
  night on macOS 27.3.1 (`testing.md`). **Submitted 2026-12-23 at 2:38 AM**
  (Daniel: "replace the 2.1.12"): 2.1.12 (32) was taken out of review, the record
  renamed V2.1.14+34, build 34 attached, the eight new screenshots and a longer
  What's New put in, all read back after a reload. Cancelling a submission drops
  its other items too: the three purchase texts (Lifetime, Monthly, the group
  name) went back to "Prepare for Submission" and were added again, each from its
  own page with Add for Review ▸ Draft macOS Submission.
  **The description can be edited while a version is "Waiting for Review"**
  (so can What's New and the keywords; a new build cannot be attached). On
  2026-12-23 its two price lines were changed that way, to $14.99 and $1.99,
  and 2.1.14 kept its place in the queue.
  **The price rise itself was made the same day**, before the approval (Daniel:
  "dont wait for the live"): Lifetime $9.99 to $14.99 at once, Monthly $0.99 to
  $1.99 from December 24 (App Store Connect takes no earlier start for a
  subscription), existing subscribers' price preserved in all 175 countries.
  Both use Apple's own conversion from the US price, except two set by hand the
  same day (Daniel): Lifetime is EUR 14.99 in the 24 euro storefronts (Apple's
  figure was 17.99, tax included; Montenegro stays at 12.99) and Monthly is
  KRW 2,200 in Korea (Apple's was 3,300). **Apple no longer adjusts the 24 euro
  Lifetime prices**, so change those by hand with the next price change. Until 2.1.14 is live the store page of 2.1.6 may still name the
  old prices in its description.
- **2.1.13 (33)** — archived and uploaded 2026-12-23 on Daniel's word
  (`build/MaxCandela-2.1.13-33.xcarchive`; "Ready to Submit" in TestFlight the
  same night). **For store users it is 2.1.12**: the only change outside
  `#if SWIFT_PACKAGE` is one `@unchecked Sendable`. Not attached to a version,
  because 2.1.12 waits for review and App Store Connect takes a new build only
  after that version is removed from review.
  - **Found just after the upload, so not in build 33:** on macOS 27 an open
    menu raises the display's live headroom to 1.2 by itself (measured with a
    plain `NSMenu`, no MaxCandela code), and the main menu read "0.20× left"
    beside Turn Boost On with the boost off. 2.1.6 to 2.1.13 have the same
    check. Fixed in `DisplayStatus.isMeaningful`, with a test, in
    2.1.14 (34).
- **2.1.12 (32)** — never shipped, replaced by 2.1.14 (34) on 2026-12-23. Source version since 2026-12-20 (Daniel: "so fix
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
- **2.1.11 (31)** — never shipped, replaced by 2.1.12 (32) on 2026-12-20.
  It added the six desktop widgets and Claude plan limits. Archived
  (`build/MaxCandela-2.1.11-31.xcarchive`), uploaded and submitted that
  morning; Daniel took it out of review the same afternoon. Its archive
  check found the post-build script running before Info.plist was written
  (see "App Store build"), fixed in `project.yml`. Screenshots are locked
  while a version waits for review; text fields are not.
- **2.1.10 (30)** — never shipped. The 17 app fixes of 2026-12-18 (AI Usage
  crashes on a damaged log timestamp or a non-finite number; clipboard
  history and shelf overwritten when Pro lapses; Extra Dock placement).
  Submitted 2026-12-18, pulled by Daniel 2026-12-20. **A wrongly numbered
  2.1.9 (30) with the same code is also in App Store Connect: never attach
  it** (the version follows the build, 30 is 2.1.10).
- **2.1.9 (29)** — never shipped. AI Usage and the Extra Dock. It was 2.1.8
  until 2026-12-14: 2.1.8 (28) was uploaded with AI Usage only, and Apple
  refuses a second upload of the same number. Submitted 2026-12-14,
  replaced by 2.1.10 (30).
- **2.1.7 (27)** — never shipped. Search Tools, the widened rating prompt,
  the App Volume naming fix, the RevenueCat 7934 fix and the welcome
  popover's new text. Submitted 2026-12-14, pulled the same day for 2.1.9.
  Everything in 27 to 31 reaches users with 2.1.12.
- **2.1.6 (26)** — **live on the Mac App Store since 2026-12-08**
  (iTunes lookup, 2026-12-13; still 0 ratings). Its version string shows
  as **"V 2.1.6+26"** on the store — typed that way into App Store
  Connect; the binary says 2.1.6. The Guideline 2.4.5(i) fix (File
  Shelf's pre-set ~/Downloads) passed review. Store copy installed on the
  dev Mac 2026-12-12; smoke-tested 2026-12-13.
- **2.1.4 (24)** — rejected 2026-12-01 (2.4.5(i)); **uploaded 2026-11-23**
  (Daniel set the numbers; same code as 2.1.0 (22), uploaded the day
  before and now superseded — attach build 24, not 22).
- **2.1.0 (22)** — uploaded 2026-11-22, superseded by 2.1.4 (24)
  (archive verified first: universal, sandboxed, seven entitlements, GA
  secret + RevenueCat key injected, no DEBUG code). This is the toolbox
  release plus the ten new tools. History: 2.0.0 (20) went to review on
  2026-11-21 with Window Snapping in it; build 21 was a 2.0.0 re-upload
  that stays unused; Daniel then chose 2.1.0.
- **1.1.8 (18)** — the bug sweep of 2026-10-01 (`history.md`). It was the store
  version until 2.1.6.
- **1.1.7 (17)** — the RevenueCat release, set 2026-09-03 (build 16 was spent on
  a first attempt); live by 2026-10-01 (iTunes lookup). Version and build both
  moved: Apple will not attach a new build to a version that has shipped.
- **1.1.5 (15)** — shipped. Contents of this release: `AppMenu` (copy/paste in our own dialogs);
  Purchases ▸ submenu; "Redeem Code…" hides for lifetime owners; menu
  figures restated as headroom *left*, reported **per display**; live
  updating — 0.2 s ticker while the menu is open plus `pollInterval`
  1 s → 0.25 s so the boost follows the brightness slider. Sheet centring
  is in for the payment sheet but **does not work for the offer-code
  sheet** — see "The offer-code sheet" in `testing.md`; that is an Apple
  out-of-process window, not a bug in our maths.
  Web copy updated to match (`/support` + home FAQ): menu paths say
  **Purchases ▸**, the headroom line describes "N× left", and the promo-code
  answer leads with `apps.apple.com/redeem` (works for every code type),
  naming the in-app sheet second with its subscription-offer-code limit.
  ⚠️ That limit is **asserted, not tested** — see the redemption note in
  `testing.md`; it can only be confirmed in the store-installed
  build. Correct this copy if it turns out the sheet takes Lifetime codes.
  The site states no version number, so nothing to bump.
