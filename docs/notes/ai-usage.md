# AI Usage (2026-12-14) — in 2.1.15 (35); NOT yet used with a real key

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
    `xcodegen generate` was run — run it before every archive.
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
  - **Ships in 2.1.15 (35)**, in review since 2026-12-23 (made for 2.1.12). `/privacy`, the App
    Review notes and both listing files say what Turn On writes or shows.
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
  holds the run loop in event-tracking mode). Same family as the open-menu
  gotcha in `CLAUDE.md`.
- **Verified:** unit tests (fixtures are each provider's documented
  example); every live endpoint answers a fake key with 401/403 →
  "key rejected" (OpenAI, Anthropic, Ollama Cloud, OpenRouter, DeepSeek,
  Kimi on both hosts); a **sandboxed** copy with no ATS exception reads a
  stand-in Ollama on 127.0.0.1 and its row fills in while the menu is open;
  Keychain write/read/delete works inside the sandbox.
  **Not verified:** any figure from a *real* account (needs real Admin /
  API keys — the parsers follow the docs, not live answers), including a
  non-zero Gemini figure; the link dialog's look and paste; the pinned
  menu-bar figure over hours.

- **Fixes of 2026-12-18 (ship in 2.1.12):**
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
  - Still **not run against a real account**.

## Open

- **Claude plan limits in AI Usage (2026-12-19) — in 2.1.12 (32), in
  review; still never clicked in a sandboxed build.** The 5-hour and weekly percentages of a Claude plan, read
  from Claude Code's status line, turned on with one click (Daniel's
  call the same day); details, what was and wasn't verified, and the
  release state are under "AI Usage" ▸ "Claude plan limits".
  Open: click Turn On in a sandboxed copy (screen unlocked); install the
  status line on a real Claude Code and compare the menu with `/usage`.
