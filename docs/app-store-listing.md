# App Store listing — 2.1.16 (build 36)

Paste-ready text for App Store Connect. Each field's text is the fenced block
under its heading, exactly as it should be pasted.

**Status: submitted 2026-12-26 at 4:30 AM, waiting for review.** The record is
**V2.1.16+36** with build 2.1.16 (36); it took the place of 2.1.15 (35). The four
texts, the version, the build and all nine screenshots were read back in App
Store Connect after a reload and match this file. The store still serves 2.1.6
(27 tools, 14 free) until Apple approves it.

- **Version field:** `V<version>+<build>` ("V2.1.16+36"). That is Daniel's
  naming; the store shows it word for word.
- **Never attach 2.1.9 (30).** It is the 2.1.10 code uploaded under the wrong
  version. Builds 27 to 31 are unused too; how each was replaced is under
  "Version history" in `docs/notes/release.md`.
- **While a version waits for review**, its text fields can be edited but its
  screenshots are locked. Changing a screenshot means taking the version out of
  review, which sends it to the back of the queue.
- Guideline 2.3 requires the listing to match the binary: re-check the claims
  below against the code if a tool changes.
- `python3 scripts/check-listing-lengths.py` checks every field's length.
  Translations for six more locales are in `app-store-listing-localized.md`;
  none has been submitted.

## Name (30 max)

```
MaxCandela
```

Unchanged. A rename also means a new domain and losing the search ranking.

## Subtitle (30 max)

```
Menu Bar Tools & XDR Boost
```

## Promotional text (170 max — editable any time without review)

```
30 Mac tools under one menu bar icon. 16 are free, including AI Usage. Pro adds screenshots with markup, an extra Dock, per-app volume and an XDR boost.
```

## Keywords (100 max, comma-separated, no spaces)

```
screenshot,clipboard,keep awake,pomodoro,ocr,bluetooth,volume,calendar,brightness,dim,hide icons
```

Words already in the name and subtitle (MaxCandela, menu, bar, tools, XDR,
boost) are left out on purpose — Apple indexes those fields too. "window
snap" went with the tool; "color picker" and "timer" were dropped for
screenshot, pomodoro, bluetooth, volume and calendar to stay under 100.
"hide icons" now also covers the free Hide Desktop Icons, which works on
macOS 27 where Hide Menu Bar Icons does not.

## Description (4000 max)

```
MaxCandela puts 30 Mac tools under one menu bar icon, searchable as you type, with widgets for your desktop. 16 tools are free with no time limit. Pro is free to try for 14 days.

FREE TOOLS
• Keep Awake — keep the display on for a set time or until you turn it off.
• Timer — a menu bar countdown with a chime.
• Focus — work and break cycles (25/5, 50/10 or 90/20 minutes) in the menu bar.
• Breaks — a 20-second look-away reminder after 20 to 60 minutes of screen time.
• Clipboard tools — case, sort, URL, Base64, JSON, hashes and more, plus a 15-item history.
• Scratchpad — floating notes that save as you type.
• Color Picker — copy any on-screen colour's hex code.
• Generate — a UUID, password, timestamp, filler text or QR code.
• Currency — convert between 30 currencies at the European Central Bank's daily rates.
• World Clock — the time in the cities you choose.
• Calendar — this month as a grid in the menu.
• Sound — switch audio devices and mute the microphone.
• System — CPU, memory, swap, disk, battery health, uptime and IP.
• AI Usage — usage, spend or balance at OpenAI, Claude, the Gemini API, Ollama, OpenRouter, DeepSeek and Kimi, plus Claude Code's tokens and your Claude plan's limits.
• Desktop — hide the desktop icons or the notch.
• Extra Dim — darker than the brightness keys allow. Any Mac.

WIDGETS
For the desktop and Notification Center:
• Switches — turn the boost, Keep Awake, Extra Dim, the Extra Dock and more on and off. Switches for Pro tools need Pro.
• Timer & Focus — start, pause and stop from the widget.
• AI Usage, System, World Clock and Currency at a glance.

PRO TOOLS
• Screenshot — capture a region, window or screen and mark it up: arrows, text, pixelate, redact, crop.
• Copy Text from Screen — copy the text in any box you drag.
• Scan QR Code from Screen — copy what a QR code or barcode on screen holds.
• Clipboard Manager — 200 entries, search, pins and optional saving.
• File Shelf — park files on a floating shelf. Convert or resize images, remove location details, merge PDFs.
• App Volume — each app's volume, from silent to 200%.
• Bluetooth — connect and disconnect paired devices in one click.
• Dim Background Windows — darken all windows but the front app's.
• Extra Dock — a second Dock for apps, files, folders and websites, on any screen or hidden at its edge.
• Hide Menu Bar Icons — tuck icons behind a chevron. macOS 26 and earlier.
• Shortcuts — run your Apple Shortcuts from the menu bar.
• Next Meeting — upcoming events with one-click Join for video calls.

DISPLAY TOOLS (also Pro)
• XDR Brightness Boost — on a MacBook Pro 14″ or 16″ with a Liquid Retina XDR display, or a Pro Display XDR, raises everyday content above the usual macOS brightness limit. Colour-calibrated, and it eases back as the display warms.
• Warmth — a warmer white, all day or only at night. Any Mac.

WHICH MACS
Except as noted, every tool works on any Mac with macOS 15.6 or later. The boost needs a display with HDR headroom: MacBook Air, iMac and standard external monitors do not have it. Use the free trial to confirm it works on your Mac before buying.

PRIVACY AND PERMISSIONS
No account. A permission is asked for only when you first use the tool that needs it: Screen Recording (Screenshot, Copy Text, Scan QR Code), Calendar (Next Meeting), Bluetooth, and System Audio Recording (App Volume; live, never recorded). Nothing these tools read leaves your Mac. AI Usage sends each key only to its own service.

PRICING
Free to download. The 16 free tools and the widgets are free to keep. MaxCandela Pro is free for 14 days from the day you first download the app, then:
• MaxCandela Pro Lifetime — $14.99, one-time purchase
• MaxCandela Pro Monthly — $1.99 per month, auto-renewing until cancelled in your App Store account settings

One purchase covers every Mac signed in to your Apple Account.

Terms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://maxcandela.com/privacy/
```

## What's New in This Version (4000 max)

The 2.1.16 part first, then 2.1.15 and everything since 2.1.6. **If customers
already have 2.1.15 by then, paste only the first section and the last line of
ALSO.** On top, because of what was asked for 2.1.15
(Daniel, 2026-12-23: "add more", then "don't delete the old one, just add it on
top of it … make it clean"). The macOS 27 fix of 2.1.14 is under ALSO, since
2.1.14 never shipped. The fan slider is not in here on purpose: the store build
doesn't have it.

```
NEW IN VERSION 2.1.16
• The menu stays open while you switch things on and off, so you can change several in a row. Press Esc or click the icon again to close it.
• Currency (free): an amount in the currencies you choose, at the European Central Bank's daily rates. Click a result to copy it, pin a rate to the menu bar, or add the new widget.
• System shows Swap Used, in the menu and, if you pin it, the menu bar.

NEW IN VERSION 2.1.15: YOUR MAC'S NUMBERS (FREE)
• Pin any System figure next to the menu bar icon: CPU, memory, free disk space, battery, battery health, uptime or local IP. Choose them under System > Show in Menu Bar.
• The System widget has a new large size that lists them all.
• Your local IP address is now hidden until you turn on System > Show Local IP. That one switch covers the menu, the menu bar and the widget.
• Battery health shows again on macOS 27.3.

ALSO NEW SINCE VERSION 2.1.6

WIDGETS (FREE)
Seven widgets for the desktop and Notification Center. Control-click the desktop, choose Edit Widgets, then MaxCandela. Add Desktop Widgets, near the top of the menu, shows the steps.

• Switches: turn the brightness boost, Keep Awake, Extra Dim, Hide Desktop Icons, Dim Background Windows and the Extra Dock on and off with one click. Also as a small widget with icons only.
• Timer & Focus: start, pause, skip or stop a timer or focus session, and watch it count down.
• AI Usage: your Claude plan's limits as rings, and what your other linked accounts have used or have left.
• System: CPU, memory, free disk space and battery.
• World Clock: the time in the cities you chose.
• Currency: the exchange rates you chose.

A switch for a Pro tool needs Pro, as in the menu. Click anywhere else on a widget to open MaxCandela's menu.

AI USAGE (FREE)
See what you have used, spent or have left at OpenAI, Anthropic (Claude), the Gemini API, Ollama, OpenRouter, DeepSeek and Kimi. Choose AI Usage > Link an Account and paste a key from that service, or sign in with Google for Gemini. Show in Menu Bar puts a figure next to the menu bar icon.

Claude Code users can link its folder to see the tokens it used on this Mac in the last hour, five hours and seven days. On a Claude Pro, Max or Ultra plan, Claude Code > Show Plan Limits adds how much of your 5-hour and weekly limits is used and when each resets. Those are Claude's own figures: Turn On adds a small script to Claude Code's status line in your .claude folder, and Turn Off Plan Limits removes it.

Your keys stay in your Mac's Keychain and go only to the service they belong to. Nothing is sent to us.

EXTRA DOCK (PRO)
A second Dock for the apps, folders, files and websites you choose. Put it anywhere on your screen, or let it hide at a screen edge until you point there. Turn it on with Extra Dock > Show Extra Dock.

• Add: drop an app, folder, file or browser link on it, or right-click it.
• Remove or reorder: right-click an icon and choose Remove from Dock, or drag icons along the dock.
• Move: point at the dock and drag the handle at its end.
• Hide: right-click it and choose Hide Extra Dock.

SEARCH TOOLS
Find any tool or setting by name: choose Search Tools, the first row under Tools, type a few letters and press Return. Command-F opens it while the menu is open. For a shortcut that works in any app, Control-Option-Command-Space, look under Options.

ALSO
• Fixed on macOS 27: a wrong figure, such as “0.20× left”, beside Turn Boost On while the boost was off.
• Turning the boost off from a maxcandela:// link or a Shortcut no longer takes several seconds now and then.
• A remembered clipboard history and your File Shelf files are kept if Pro ends, and return with it.
• Bug fixes and behind-the-scenes improvements.

UPDATING FROM VERSION 1?
MaxCandela is now a menu bar toolbox: 30 Mac tools under the same sun icon, 16 of them free. A click on the icon still toggles the brightness boost for you; double-click or right-click opens the menu. Change that under Options.
```

## URLs

```
Support URL:        https://maxcandela.com/support/
Marketing URL:      https://maxcandela.com/
Privacy Policy URL: https://maxcandela.com/privacy/
```

## Categories

Primary: **Utilities** (matches `LSApplicationCategoryType` in Info.plist).
Secondary: **Productivity**.

## In-app purchases

Product IDs must not change — the code looks them up by ID.

| Product ID | Display name | Description |
|---|---|---|
| `com.maxcandela.pro.lifetime` | MaxCandela Pro Lifetime | Unlock every Pro and display tool. Pay once. |
| `com.maxcandela.pro.monthly` | MaxCandela Pro Monthly | Every Pro and display tool. Cancel anytime. |

Subscription group display name: **MaxCandela Pro**. These three texts went to
review with 2.1.12 on 2026-12-20 and again with 2.1.14 and 2.1.15 on 2026-12-23; the ones they replace described a brightness
app ("Unlock full display brightness forever").

## App Review notes

```
MaxCandela is a menu bar toolbox with no window and no Dock icon: click the sun icon in the menu bar to open the menu. (On a Mac that ran version 1: double-click or right-click.) The default menu is taller than a MacBook screen and scrolls; Options > Menu Layout > Grouped by Category fits. Quit MaxCandela is always the last row.

NO SPECIAL HARDWARE NEEDED
The XDR brightness boost needs a MacBook Pro 14"/16" with a Liquid Retina XDR display or a Pro Display XDR; elsewhere that row says no boost is available. Every other tool works on any Mac (Hide Menu Bar Icons is not shown on macOS 27).

FREE: every tool under Tools, Extra Dim and all widgets.
PRO ("Display" and "Pro Tools"): unlocked by the 14-day trial or either in-app purchase; afterwards "… — Pro" rows open the purchase dialog. Quit and Purchases > Restore Purchases are always available.

CURRENCY (free: Tools > Currency): downloads the European Central Bank's public daily rates file. No key or account; nothing about the user is sent.

SYSTEM (Tools > System): any figure can be pinned to the menu bar; the local IP is hidden until Show Local IP is on.

NEW: WIDGETS AND AN APP GROUP
Seven widgets (Control-click the desktop > Edit Widgets > MaxCandela): Switches, Switches (Icons Only), Timer & Focus, AI Usage, System (now also large), World Clock, Currency.
• New entitlement: application-groups (YU66583SCF.com.maxcandela.MaxCandela), on the app and its widget extension only. The app saves what the widgets show as small files in that container; the extension reads them.
• Widget buttons are App Intents. The extension posts a distributed notification to the app, which acts under the menu's rules: a Pro switch needs the trial or a purchase, off is never restricted. If the app is not running, the extension opens it with NSWorkspace, not activated, with no window.

NEW: AI USAGE (free: Tools > AI Usage)
Usage, spend or balance from the user's own accounts at the seven services in its menu, via documented APIs. The user's key is kept in the Keychain and sent only to that service. No demo account: to test, link a provider with any text as the key; it is rejected and nothing is saved. Gemini uses Google sign-in (ASWebAuthenticationSession, read-only Cloud Monitoring); verification is pending, so Google shows an "unverified app" notice.

CLAUDE PLAN LIMITS (AI Usage > Claude Code)
For users of Anthropic's Claude Code. The user links its folder (~/.claude) in an open panel. Show Plan Limits… explains it. Only if the user clicks Turn On does the app write in that folder: a shell script (maxcandela-limits.sh), a statusLine entry in Claude Code's settings.json (an existing one is never replaced; the rest of the file is untouched) and maxcandela-limits.json. Claude Code, not MaxCandela, runs the script as its documented status line; it saves the plan's limit figures to that file and sends nothing. Turn Off Plan Limits… removes all three. If the write fails, a dialog offers the steps as a Terminal command to copy; the app runs nothing itself.

PERMISSIONS AND ENTITLEMENTS
Asked for on first use, never at launch. Nothing they reach is transmitted. No Accessibility API, no private APIs.
• Screen Recording: Screenshot, Copy Text from Screen, Scan QR Code from Screen. Only what the user picks is captured; text and codes are read on-device.
• Calendar: Next Meeting. Bluetooth: connects paired devices, reads their battery level.
• System Audio Recording (device.audio-input): App Volume. A Core Audio process tap replays an app's sound at the chosen level, never recorded. The microphone is never opened.
• files.user-selected.read-write: File Shelf and Extra Dock keep read-only bookmarks of files the user drops or picks. Convert and Screenshot's Save… write only where the user picks.

OTHER
• Extra Dock (new; Pro Tools > Extra Dock) opens apps via NSWorkspace and websites in the browser; auto-hide reads only the pointer position.
• No data collected beyond the privacy label's anonymous analytics.
```

## Screenshots

Nine, in `assets/screenshots/store/`. The first eight were re-made 2026-12-23 on
macOS 27 and uploaded that night, 9-system that afternoon. **For 2.1.16, 1 to 6, 8
and 9 were re-made 2026-12-26** (Currency in the menu and among the widgets, 30
tools, Swap Used); 7 is the same file. Upload in this order: 1-toolbox, 2-calendar,
3-focus, 4-clipboard, 5-present, 6-generate-and-clocks, 7-extra-dock, 8-widgets,
9-system. Up to ten are allowed, and only the first three appear in search results.

- **1 to 6, 8 and 9 need 2.1.16**: they show Currency or Swap Used. Guideline 2.3 wants the pictures to match the binary.

- `scripts/make-app-screenshots.sh` makes them from the real menus.
- No price words in a caption, and "free" counts as one (Guideline 2.3.7
  rejected 2.1.4 for it).
- None shows the brightness effect itself, and none shows the Screenshot
  tool's editor (a version was made and dropped, Daniel's call).

## Still open

- **AI Usage has not been run against a real account.** Only the "key rejected"
  path and a zero Gemini figure have been seen. Link one real key and compare
  the figure with the provider's own page.
- **Never run:** running a shortcut, connecting a Bluetooth device. The smoke
  tests in `docs/notes/testing.md` say what was run on which build.
- **Keywords are unchanged since 2.1.4.** "dock" would fit in place of "dim" or
  "ocr"; "ai usage" needs another word dropped to stay under 100.
- The M5 Pro / M5 Max caveat is in the app as a one-time notice and on the site,
  but not in the description.
