# App Store listing — 2.1.10 (build 30)

Paste-ready text for App Store Connect, for **2.1.10** — the update that
adds **AI Usage** (free) and **Extra Dock** (Pro). **Attach build 2.1.10
(30)** (uploaded 2026-12-18, 19:51 KST): build 2.1.9 (29), in review since
2026-12-14, lacks the bug fixes of 2026-12-18. **There is also a 2.1.9 (30)
in App Store Connect: do not attach it.** Claude uploaded it on 2026-12-18
with the wrong version; Daniel's numbering moves the version with the build
(2.1.9 is 29, 2.1.10 is 30), and the same code was archived again as
2.1.10 (30). It was first meant to be 2.1.8: **2.1.8 (28)**,
uploaded 2026-12-14, has AI Usage but not Extra Dock, and Apple refuses a
second 2.1.8 (28), so Daniel moved the release to 2.1.9 (29). Do not attach
build 28. 2.1.7 (27) was submitted 2026-12-14 and
was still "Waiting for Review" when 2.1.9 was archived; its own notes
(Search Tools) are repeated in "What's New" below, so this text works
whether a user comes from 2.1.7 or 2.1.6. Changed from 2.1.7: the counts (29
tools, 15 free), the free and Pro lists, the privacy paragraph, What's New
and the review notes.

**Version field in App Store Connect: `V2.1.10+30`** — Daniel's naming,
"V<version>+<build>" (2026-12-14: "that's what this build should be
called"). The store shows it verbatim in the version history, as it did
"V 2.1.6+26". The record is named V2.1.9+29 while build 29 is attached:
rename that record to V2.1.10+30 when build 2.1.10 (30) goes on it, rather
than adding a second one.

**Pasted into V2.1.10+30 on 2026-12-18 (late evening KST) and saved, not
submitted:** the description, What's New and the App Review notes below,
checked character for character against this file after a reload. They
replace the 2026-12-14 text, which promised usage and spend at every AI
service (DeepSeek and Kimi show a balance only; the Gemini API shows requests
and output tokens, no money) and said every tool but the boost works on any
Mac (Hide Menu Bar Icons is not offered on macOS 27). The App Review contact
email was changed the same evening from hello+maxcandela@ to
maxcandela@nelera.net. **The owner submitted V2.1.10+30 for review that
evening.**

Guideline 2.3 requires the listing to match the binary.
Translations for six more locales are in `app-store-listing-localized.md`.
Character counts are checked by `scripts/check-listing-lengths.py`; every
claim was checked against the code on 2026-11-22, and the AI Usage and
"Which Macs" claims again on 2026-12-18. Re-check if the tools change
before submission.

Each field's text is the fenced block under its heading, exactly as it should
be pasted.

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
29 Mac tools under one menu bar icon. 15 are free, including AI Usage. Pro adds screenshots with markup, an extra Dock, per-app volume and an XDR boost.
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
MaxCandela puts 29 Mac tools under one menu bar icon, searchable as you type. 15 are free with no time limit. Pro is free to try for 14 days.

FREE TOOLS
• Keep Awake — keep the display on for a set time or until you turn it off.
• Timer — a menu bar countdown with a chime.
• Focus — work and break cycles (25/5, 50/10 or 90/20 minutes) in the menu bar.
• Breaks — a 20-second look-away reminder after 20 to 60 minutes of screen time. Never takes focus.
• Clipboard tools — case, sort, URL, Base64, JSON, SHA-256, JWT and more, plus a 15-item history.
• Scratchpad — floating notes that save as you type.
• Color Picker — copy any on-screen colour's hex code.
• Generate — UUID, password, timestamp, ISO date, filler text, or a QR code of what you copied.
• World Clock — the time in the cities you choose.
• Calendar — this month as a grid in the menu.
• Sound — switch audio devices and mute the microphone.
• System — CPU, memory, disk, battery health, uptime and IP, pinnable to the menu bar.
• AI Usage — usage, spend or balance at OpenAI, Claude, the Gemini API, Ollama, OpenRouter, DeepSeek and Kimi, and Claude Code's tokens on this Mac.
• Desktop — hide the desktop icons, or the notch behind a black strip.
• Extra Dim — darker than the brightness keys allow. Any Mac.

PRO TOOLS
• Screenshot — capture a region, window or screen and mark it up: arrows, boxes, text, highlighter, pixelate, redact, crop. Copy or save.
• Copy Text from Screen — copy the text in any box you drag. Recognised on your Mac.
• Scan QR Code from Screen — copy what a QR code or barcode on screen holds.
• Clipboard Manager — 200 entries, search, pins and optional saving.
• File Shelf — park files on a floating shelf. Convert images to JPEG, PNG or HEIC, resize, remove location details, merge PDFs.
• App Volume — each app's volume, from silent to 200%.
• Bluetooth — connect and disconnect paired devices in one click, with battery levels where reported.
• Dim Background Windows — darken all windows but the front app's.
• Extra Dock — a second Dock for apps, files, folders and websites, on any screen or hidden at its edge.
• Hide Menu Bar Icons — tuck icons behind a chevron. macOS 26 and earlier.
• Shortcuts — run your Apple Shortcuts from the menu bar.
• Next Meeting — upcoming events with one-click Join for video calls, also in the Calendar grid.

DISPLAY TOOLS (also Pro)
• XDR Brightness Boost — on a MacBook Pro 14″ or 16″ with a Liquid Retina XDR display, or a Pro Display XDR, raises everyday content above the usual macOS brightness limit. Colour-calibrated, and it eases back as the display warms. Works with Shortcuts and Siri.
• Warmth — a warmer white, all day or only at night. Any Mac.

WHICH MACS
Except as noted, every tool works on any Mac with macOS 15.6 or later. The boost needs a display with HDR headroom: MacBook Air, iMac and standard external monitors do not have it. Use the free trial to confirm the boost works on your Mac before buying.

PRIVACY AND PERMISSIONS
No account. Permissions are requested only when you first use the tool that needs one: Screen Recording for Screenshot, Copy Text and Scan QR Code; Calendar for Next Meeting; Bluetooth for Bluetooth; System Audio Recording for App Volume (live, never recorded). File Shelf opens only the files you drop on it. Nothing these tools read leaves your Mac. AI Usage sends each key you link only to its own service. Clipboard history is off until you turn it on and skips passwords from password managers.

PRICING
Free to download. The 15 free tools are free to keep. MaxCandela Pro is free for 14 days from the day you first download the app, then:
• MaxCandela Pro Lifetime — $9.99, one-time purchase
• MaxCandela Pro Monthly — $0.99 per month, auto-renewing until cancelled in your App Store account settings

One purchase covers every Mac signed in to your Apple Account.

Terms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://maxcandela.com/privacy/
```

## What's New in This Version (4000 max)

```
NEW: AI USAGE (FREE)
See what you have used, spent or have left at your AI services without opening their dashboards: OpenAI, Anthropic (Claude), the Gemini API, Ollama, OpenRouter, DeepSeek and Kimi. Open AI Usage, choose Link an Account, and paste a key from that service, or sign in with Google for Gemini. Claude Code users can also see the tokens Claude Code used on this Mac in the last hour, five hours and seven days, read from its own log files. Show in Menu Bar puts a figure next to the menu bar icon.

Your keys stay in your Mac's Keychain and go only to the service they belong to. Nothing is sent to us. Unlink removes a key from your Mac and tells you where to delete it at the service.

NEW: EXTRA DOCK (PRO)
A second Dock for the apps, folders, files and websites you choose. Put it anywhere on your screen, or let it hide at a screen edge until you point there. The apps you have open follow a divider, as on the Dock. Turn it on with Extra Dock > Show Extra Dock.

• Add: drop an app, folder, file or browser link on it, or right-click it and choose Add App, Add Folder or File or Add Website. To keep an open app, right-click it and choose Keep in Dock.
• Remove: right-click an icon and choose Remove from Dock. Nothing on your Mac is deleted.
• Move: drag icons along the dock to reorder them. To move the dock, point at it and drag the handle that appears at its end.
• Hide: right-click it and choose Hide Extra Dock, or turn on Control-Option-Command-D. Bring it back with Extra Dock > Show Extra Dock.
• Forgot how? Right-click the dock and choose How to Use the Extra Dock.

Both are in the Tools list. If you group the tools (Options > Menu Layout), AI Usage is under Devices & System and Extra Dock under Windows & Desktop.

ALSO NEW RECENTLY: SEARCH TOOLS
Find any tool or setting by typing its name. Choose Search Tools, the first row under Tools, type a few letters, then press Return to run it. Options can also open it from any app with Control-Option-Command-Space (off by default).

• App Volume shows Google Chrome under its own name instead of one of its helper processes.
• Bug fixes and behind-the-scenes improvements.

UPDATING FROM AN OLDER VERSION?
MaxCandela is now a menu bar toolbox: 29 Mac tools under the same sun icon, 15 of them free. The brightness boost is still here.

• Free tools: Keep Awake, Timer, Focus (work and break cycles), Breaks (look-away reminders), clipboard tools with a short history, Scratchpad, Color Picker, Generate (UUIDs, passwords, timestamps and QR codes), World Clock, a Calendar month view, Sound, a System read-out, AI Usage, Desktop (hide desktop icons or the notch) and Extra Dim.
• Pro tools: Screenshot with a markup editor, Copy Text and Scan QR Code from Screen, a clipboard manager, File Shelf with image conversion and PDF merging, App Volume for per-app volume, Bluetooth quick-connect, Dim Background Windows, Extra Dock, Shortcuts, Next Meeting with your events in the Calendar view, Hide Menu Bar Icons (macOS 26 and earlier), Warmth and the XDR brightness boost.
• Shortcuts actions: turn the boost on, off or toggle it from the Shortcuts app, Spotlight or Siri, or from Raycast, Alfred and other launchers with maxcandela://boost/on, /off and /toggle links.
• Options: your own keyboard shortcut, pause the boost on battery, boost only in chosen apps, choose which display to boost, launch at login, and a Menu Layout that groups the tools into five short menus.
• Pro is free to try for 14 days.
• If you used MaxCandela before, a click on the icon still toggles the boost; double-click or right-click opens the menu. Change it under Options.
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
| `com.maxcandela.pro.lifetime` | MaxCandela Pro Lifetime | Every Pro tool, the XDR boost and Warmth, forever. |
| `com.maxcandela.pro.monthly` | MaxCandela Pro Monthly | Pro tools, the XDR boost and Warmth, billed monthly. |

Both descriptions used to describe a brightness unlock only, and then "every
display tool", which stopped being true when Extra Dim went free; update them, and
re-shoot the IAP review screenshot (the paywall now lists the Pro tools).
Apple's limits for these two fields are short — check them in the form.

## App Review notes

```
MaxCandela is a menu bar toolbox with no window and no Dock icon: click the sun icon in the menu bar to open the menu. (On a Mac that used an earlier version, a single click toggles the brightness boost; double-click or right-click opens the menu.)

MENU LAYOUT AND QUIT
The default flat menu is taller than a MacBook screen, so macOS scrolls it; Options > Menu Layout > Grouped by Category fits it on screen. Quit MaxCandela is always the last row.

NO SPECIAL HARDWARE NEEDED
The XDR brightness boost needs a MacBook Pro 14"/16" with a Liquid Retina XDR display or a Pro Display XDR; elsewhere that row explains no boost is available. Screen recordings can't show the boost. Every other tool works on any Mac, except Hide Menu Bar Icons, which is not shown on macOS 27.

FREE: Keep Awake, Timer, Focus, Breaks, Clipboard, Scratchpad, Color Picker, Generate, World Clock, Calendar, Sound, System, AI Usage, Desktop, Extra Dim. No purchase or permission.

PRO ("Display" and "Pro Tools"): unlocked by the 14-day trial or either in-app purchase; afterwards shown as "… — Pro" rows that open the purchase dialog. Quit and Purchases > Restore Purchases are always available.

NO ACCESSIBILITY
No tool uses the Accessibility API; the app never asks for it.

PERMISSIONS AND ENTITLEMENTS
Requested only on first use of the tool, never at launch. Nothing they give access to is transmitted.
• Screen Recording — Screenshot (Pro Tools > Screenshot > Capture Region…), Copy Text from Screen, Scan QR Code from Screen. Only what the user picks is captured; text and codes are read on-device with Vision.
• Calendar (personal-information.calendars) — Pro Tools > Next Meeting > Allow Calendar Access…. The Calendar month view only uses access already granted.
• Bluetooth (device.bluetooth) — Pro Tools > Bluetooth > Allow Bluetooth Access…. Connects or disconnects paired devices; reads the GATT Battery Level where offered.
• System Audio Recording (device.audio-input) — Pro Tools > App Volume: play sound in an app, move its slider off 100%. A Core Audio process tap replays it at that level, live, never recorded. The microphone is never opened.
• files.user-selected.read-write — File Shelf and Extra Dock bookmark files the user drops or picks, read-only. AI Usage's Claude Code row reads the log folder the user picks. Convert and Screenshot's Save… write only where the user picks in a save panel or folder picker. No pre-set save location, no Downloads entitlement.
• Dim Background Windows reads only window bounds and owner PIDs. No pixels, no permission.

AI USAGE (new, free: Tools > AI Usage)
Usage, spend or balance from the user's own accounts at OpenAI, Anthropic, Google (Gemini API), Ollama, OpenRouter, DeepSeek and Kimi, via documented APIs. The user pastes their own key; it is kept in the Keychain and sent only to that service. No demo account: the accounts are the user's own. To test, link a key-based provider with any text: it says the key was rejected and saves nothing. Gemini uses Google sign-in (ASWebAuthenticationSession, read-only Cloud Monitoring); Google's verification of our app is pending, so Google shows an "unverified app" notice. No new entitlement.

CLIPBOARD
History is off by default (Tools > Clipboard > Keep Clipboard History), in memory only unless the Pro option "Remember After Quit" saves it in the app's container. Password-manager items are skipped.

OTHER
• Desktop draws click-through windows at desktop level. No screen capture.
• Extra Dock (new; Pro Tools > Extra Dock): apps open via NSWorkspace, websites in the default browser; auto-hide reads only the pointer position. No permission.
• Breaks counts screen time from lock and sleep notifications, not input.
• Shortcuts runs the user's shortcuts via shortcuts://. App Intents and maxcandela://boost/on|off|toggle follow the menu's rules: boost on needs the trial or a purchase; off is never restricted.
• No private APIs. No data collected beyond the anonymous analytics in the privacy label.
```

## Before submitting — not done

- **Screenshots for this release (made for 2.1.9, same for 2.1.10) are done (2026-12-14):** seven in
  `assets/screenshots/store/`, all re-shot from build-29 code after the
  smoke test (so the Extra Dock menu shows "Hide Extra Dock" and "How to Use
  the Extra Dock…"). Shot 1 says "29
  Mac tools", every menu has the AI Usage and Extra Dock rows, and the new
  **7-extra-dock.png** shows the Extra Dock menu with the dock under it
  (Apple's apps, two folders and the site — set in screenshot mode, not this
  Mac's apps). The full menu is 1,018 pt now and macOS scrolls it even on a
  16" MacBook Pro, so the composer fades it out below App Volume. In App
  Store Connect, replace all six and add the seventh (up to ten are allowed;
  drag it to second place if the dock should show in search results, where
  only the first three appear).
- **Counts are 29 / 15 everywhere (done):** the site, its menu image
  (`MenuMock` 278×1018, `.menu-shot` margin −455 px) and `og.png`
  (`scripts/make-hero.swift`) since 2026-12-14, deployed that evening ahead
  of approval on Daniel's OK; `app-store-listing-localized.md` since
  2026-12-18.
- **2.1.10 only:** AI Usage has not been run against a real account; only
  the "key rejected" path and a zero Gemini figure have been seen. Link at
  least one real key and compare with the provider's own page before
  submitting.
- Keywords are unchanged; "ai usage" or "dock" would need another word
  dropped to stay under 100 ("dock" fits in place of "dim" or "ocr").

- **Smoke test of the live 2.1.6 store build, 2026-12-13** (CLAUDE.md,
  "Smoke test of 2.1.6"): every free tool, the boost, Extra Dim, Warmth, the
  links, the shortcut, Hide Menu Bar Icons and the clipboard manager work
  sandboxed. The Pro tools behind permissions followed on 2026-12-14 —
  Screenshot, Copy Text, Scan QR Code, Next Meeting, Bluetooth (listing),
  App Volume, File Shelf (drop, convert, save sheet) and Dim Background
  Windows all work. Not run: running a shortcut, connecting a Bluetooth
  device.
- The site's menu capture and og.png were re-made 2026-12-14 from the
  1,018-pt menu, which has the AI Usage and Extra Dock rows (see above).
- Screenshots: 1-toolbox, 2-calendar, 3-focus, 4-clipboard, 5-present,
  6-generate-and-clocks, 7-extra-dock. If the old "Snap windows into place"
  screenshot is still in App Store Connect, delete it. None shows the
  brightness effect itself, and none shows the Screenshot tool's editor (a
  version was made and dropped — Daniel's call).
- The M5 Pro / M5 Max caveat is in the app as a one-time notice and on the
  site; it is not in the description.
- Privacy label: no new data leaves the Mac and there are no new analytics
  events, so the declared categories do not change.
