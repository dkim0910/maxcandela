# Finished work

What was done and why, moved out of `CLAUDE.md`. Each entry was written at the
time: test counts, versions, prices of the day and "not yet" remarks are true
on its date, not today. Versions and uploads are in `release.md`.

## App

- **Two bugs from the smoke test of 2026-12-20, fixed in 2.1.12 (32).** (1) The boost's "off" from
  a widget or a `maxcandela://` link ran 0.6 to 12 s late in about a
  third of tries: the render loop starved the main queue (see the 30 Hz
  gotcha). Any main-queue work was held up while the boost was on, so
  older builds with this loop have it too. After the fix: 0 late of 11
  links and 16 widget presses; lift and headroom constant over a 35 s
  hold. (2) Pressing the ☀️ through Accessibility did nothing
  (`NSApp.currentEvent` is nil then); it now opens the menu, in toggle
  mode too. Measured on the sandboxed debug copy. Not run: VoiceOver
  itself, a Release build, the boost judged by eye at 30 Hz.
- **Rating request widened to tool users (2026-12-13; was the growth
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
- Project scaffold: SwiftPM manifest, docs, source skeleton, tests.
- Monorepo layout: `apps/macos` + `apps/web` + `scripts/`.
- Menu-bar icon opens the menu (toggle, status, purchases, Legal, Quit).
- Web app: Next.js static export, nav-bar toggle, HDR video assets
  (`scripts/generate-hdr-video.sh`), `dynamic-range` detection.
- Web boost verified on hardware (fullscreen multiply-blend; verified with
  3 nit levels at the time — the selector was since removed; the code now
  picks the 1600-nit PQ clip, or the HLG clip where HEVC is unavailable).
- Native trigger + gamma lift implemented; live 1 s headroom poll/clamp.
- Native gamma lift verified on hardware — table path with >1.0 values
  works. Color washout fixed via encoded-gain math + calibration-preserving
  tables (see boost mechanism section).
- Color fidelity verified on hardware after the encoded-gain fix (in daily
  use since, no washout).
- StoreKit 2 paywall: 5-day trial, $9.99 lifetime / $0.99 monthly IAP,
  restore purchases, transaction listener; off/quit never gated. Paywall +
  first-run welcome dialogs use the brand logo (bundled `AppIcon.png`
  resource). Debug: `MAXCANDELA_FORCE_TRIAL`, `MAXCANDELA_FORCE_WELCOME`.
- First-run onboarding: welcome popover anchored to the ☀️ status item
  ("MaxCandela lives up here") so users find the menu-bar-only app.
- Brand mark everywhere, from **one source of truth**:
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
- Packaging: Info.plist, sandbox entitlements, generated icon,
  `bundle-macos.sh` (.app verified locally with ad-hoc signing; --pkg for
  App Store).
- Web: marketing page (hero, live demo, features, pricing, FAQ) + UX
  polish (anchor scroll-margin, ScrollLink so nav/CTAs don't pollute the
  back stack, thermal-dim explanation copy).
- Verify gamma/EDR APIs work inside the **sandboxed** build — confirmed via
  the codesigned `dist/MaxCandela.app` (boost + thermal work sandboxed).

## Analytics, site and licence

- Google Analytics configured & LIVE. Web Measurement ID `G-2E5J2Q7FC8` in
  `apps/web/lib/analytics.ts`; app uses the same ID (baked into
  `Resources/Info.plist`) + API secret injected from the gitignored `.env`
  (Xcode build-phase and the CLI bundler). App events: app_launch,
  boost_enabled/boost_disabled, paywall_shown, purchase_completed; web:
  page views + boost toggle. DEBUG never sends. `/privacy` discloses it.
- RevenueCat conversion tracking (2026-09-03) — code complete, builds,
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
- Google AdSense **removed** (2026-08-27). The loader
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
- App menu polish: trial countdown (`Free trial — N days left`) + hover
  tooltip on the ☀️; menu now shows the *real live* headroom instead of the
  inflated theoretical max; brand logo in the paywall + welcome dialogs.
- Web legal pages: /privacy, /terms (incl. subscription disclosures),
  /support, /about — shared footer links from every page. App Store
  Connect requires the Privacy Policy + Support URLs, so the site must be
  **deployed** before submission (any static host; out/ is the artifact).
- Web: site-wide instant boost (BoostProvider in root layout, priming,
  next/link navigation, sessionStorage restore); glow-free CSS.
- Thermal-aware protection: `ThermalMonitor` eases the boost as the Mac
  warms and — at critical — actively **dims below native** (`criticalDim`
  0.8) to shed heat; fan control documented as impossible in-sandbox.
- **Thermal protection actually reachable (2026-07-27).** Users reported a
  hot screen with no protection, and they were right: it hung off
  `ProcessInfo.thermalState`, which never leaves `.nominal` for display
  heat, and the ceiling reached only the gamma lift, never the EDR trigger —
  so even at critical the panel stayed in HDR mode and just *looked*
  dimmer. Now a three-axis guard (panel-exposure model, chassis
  thermometer, OS state) drives a proportional ceiling and drops EDR when
  cut. Also fixed: the thermal notification ran `refreshTargets()` off the
  main thread. Hardware-verified; see "Thermal handling".
  Versioned as **1.0.9 (9)** — LIVE on the Mac App Store since 2026-07-27.
- SEO: domain maxcandela.com wired (`lib/site.ts`), canonical + OG/Twitter
  tags + `og.png`, `sitemap.xml` + `robots.txt`, JSON-LD SoftwareApplication
  structured data (with prices, no fake ratings), per-page meta descriptions.
- **SEO audit + repair pass (2026-08-27).** The headline bug: the root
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
- **Home page was 10.45 MB of images (2026-08-27).**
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
- Sitemap `lastmod` is derived from git (2026-08-27). It was hardcoded
  `2026-07-21` on all five routes while four had been edited later, and a
  lastmod contradicting the `Last-Modified` header gets the signal
  discarded site-wide, not merely ignored. `app/sitemap.ts` now runs
  `git log -1 --format=%cI -- <source>` per route, so `deploy-web.yml`
  needs `fetch-depth: 0`. Do **not** replace this with `new Date()` —
  build time makes all five routes claim they changed on every deploy,
  which is the same falsifiable pattern and never self-corrects.
  `changeFrequency`/`priority` dropped: Google states outright it ignores
  both, and the old comment implied they did something.
- IndexNow submits only what changed (2026-08-27) and reads the sitemap
  from the **built artifact**, not the live URL — Pages serves through a
  CDN, so a post-deploy fetch could return a cached sitemap missing a new
  route. A change to one page's source submits that route; anything shared
  (layout, components, CSS, public assets) submits all five. Note the
  changed-file test counts lines instead of using `grep -qv`: that exit
  status is **not** consistent across grep implementations (Daniel's local
  grep is ugrep, CI is GNU grep) and getting it backwards silently mails
  the wrong URL list.
- Web deployment: LIVE at https://maxcandela.com via GitHub Pages +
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
- Update / refresh the website UI — visual design pass on the current dark
  theme (hero, sections, spacing, imagery) to make it feel more polished.
- After the next deploy, verify ownership in **Google Search Console** and
  submit `https://maxcandela.com/sitemap.xml` (this is what gets indexed).
- **Trial enforcement (2026-07-27) — was a total paywall bypass.**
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
- **Trial starts at download, not first open — SETTLED 2026-07-28, do not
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
- Trial clock hardening: uses the App Store receipt's original purchase
  date (`AppTransaction.shared`) as the trial start, tamper-proof, with a
  UserDefaults first-launch fallback for dev builds.
- Graceful behavior on non-EDR displays: clicking the icon on a display
  with no EDR headroom shows a "no boost available" explanation instead of
  flipping to a do-nothing on-state. Copy lives in `SupportMessages` and is
  model-specific — **never write "M1 or newer"**, an M1/M3 MacBook Air has
  no XDR panel and never boosts (this exact confusion cost the 1.0.4
  review). `SupportMessagesTests` fails the build on a bare "M1" claim.
- Guideline 3.1.2 compliance (2026-07-20, after the 2.1 info-request
  rejection): paywall alert now spells out title/length/price + auto-renewal
  terms with clickable Terms of Use / Privacy Policy links (NSTextView
  accessory); right-click menu gained Terms of Use + Privacy Policy items
  and a renewal tooltip on Subscribe. Reply draft for the rejection lives
  in `docs/app-review-reply.md` (superseded by the 1.0.4 reply in the same file).
- 1.0.4 rejection (2026-07-20, 5 issues) — app-side fixes DONE, shipping as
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
- Support address is `maxcandela@nelera.net` (`SUPPORT_EMAIL` in
  `apps/web/app/support/page.tsx`; no "hello+" since 2026-12-18). The app
  links the support *page*, not a mailto, so the address can change without
  an app update.
- Need to update the image in our web
- Need to update the image in the app
- Real App Store badge asset + store URL on the web page — live, not
  placeholders: `APP_STORE_URL` (`apps/web/lib/site.ts`) drives the hero
  badge (`public/download-on-mac-app-store.svg`) and both pricing CTAs.
- Promo codes: told the users how to redeem, **and corrected the premise**.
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
- Copy/paste in app dialogs (2026-07-28): ⌘V did nothing in the redeem-code
  sheet and the paywall text view because `NSApp.mainMenu` was never set —
  AppKit matches command keys against the main menu before the responder
  chain sees them, so with no Edit menu `paste:` was never sent. Fixed with
  `AppMenu` (App + Edit menus, nil targets → first responder), installed in
  `applicationDidFinishLaunching`. Also: the StoreKit sheets now centre
  themselves. A sheet hangs off its parent window's top edge, and the
  invisible anchor window carried a fixed `+120` offset tuned for the
  payment sheet, so the differently-sized redeem sheet sat off-centre —
  `centerAttachedSheet` now measures the sheet and nudges the anchor.
- **Bug sweep (2026-10-01)** — build + 55 tests + `tsc` + `npm run build`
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
- **Third SEO pass (2026-10-01).** Run with the `claude-seo` plugin's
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
- *(2026-12-13: consent bar + Consent Mode v2 built — see "Cookie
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

- **Second SEO pass (2026-08-27).** New page **`/how-it-works/`** —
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
- **Browser demo is macOS-gated (2026-08-27).** It was gated on
  `(dynamic-range: high)` alone, which matches on iPhone 12+ and many HDR
  Android phones — so the toggle lit up on a phone, and the fullscreen
  multiply overlay really engaged, for a macOS-only product whose FAQ calls
  the demo "an honest test" of whether the app will work. `BoostProvider`
  now detects the platform (`userAgentData.platform`, falling back to
  `navigator.platform` + `maxTouchPoints === 0` so iPadOS's Mac-spoofing UA
  doesn't pass) and shows a distinct "open this on a MacBook Pro" state.
  Priming is gated on it too — no reason to play HDR video on a phone
  battery. Long status text moved out of the pill into a line beneath it.

## Console-side (from the 2026-08-27 SEO audit)

- *(Verified 2026-12-04: `http://maxcandela.com/` now 301s to
  `https://`.)* **Enforce HTTPS on GitHub Pages.** `curl -sSI http://maxcandela.com/`
  returns `200`, not a redirect — every page is reachable over plain HTTP,
  and the Pages API reports `"https_enforced": false`. Repo Settings →
  Pages → check **Enforce HTTPS**. This also fixes the legacy
  `dkim0910.github.io/maxcandela/` redirect, which currently points at
  `http://`.
- *(Verified 2026-12-04: `https://www.maxcandela.com/` completes TLS and
  301s to the apex.)* **Fix or remove the `www` record.** `www.maxcandela.com` resolves to the
  Pages IPs but the certificate covers the apex only (`CN = *.github.io` is
  served), so a browser shows a full "connection is not private"
  interstitial before the (correct) 301 ever runs. Either re-save the
  custom domain in Settings → Pages to reissue a cert covering `www`, or
  delete the `www` DNS record so it stops resolving.
- **App Store privacy label fixed (2026-09-03).** It read "Data Not
  Collected" for a month while 1.1.5 sent GA4 events. Now declares
  **Identifiers → User ID + Device ID**, **Purchases → Purchase History**,
  **Usage Data → Product Interaction**, each "Analytics / not linked to
  identity / not used for tracking". Label edits publish immediately, so
  the listing is a few days *ahead* of the live build on the two
  RevenueCat items (Purchases, User ID) until the next build ships —
  over-declaring is harmless; the reverse was the compliance problem.
- *(2026-12-13: shipped inside 2.1.6 — the store-installed build carries
  `RCPublicAPIKey` and the GA secret, checked in its Info.plist.
  1.1.7 itself was live by 2026-10-01. Left: open the RevenueCat dashboard and confirm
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
- *(Checked in the Bing console 2026-12-04: **verified** — via the GSC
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
- *(2026-11-22: `/betterdisplay-alternative/` built — see "BetterDisplay
  follow-ups". The Vivid page below is still not.)*
- *(2026-12-04: `/vivid-alternative/` built — sitemap + footer, same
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
- *(2026-11-21: built as `ReviewPrompt` — see "Beyond the boost". The
  original note follows.)* App Store ratings: the listing has **0 ratings after ~5 weeks**, and the
  app never asks — `grep -rn 'SKStoreReviewController\|requestReview'
  apps/macos/Sources/` finds nothing. Ratings are an App Store ranking
  input and the most visible trust signal on the product page. Worth adding
  behind a conservative trigger (licensed user, after N successful boost
  sessions, never in DEBUG, never gated on the boost working). Not built —
  it changes shipping-app UX and needs a release, so it is Daniel's call.
- `npm run lint` fixed (2026-12-13): `eslint .` with a flat
  `eslint.config.mjs` (`eslint-config-next` core-web-vitals +
  typescript). ESLint is held at 9 — the React, import and a11y plugins
  don't declare ESLint 10 support. `@next/next/no-img-element` is off
  (static export has no image optimizer). It found three real errors:
  a ref written during render in `BrightnessUnlocker.tsx` (moved into an
  effect) and two intended read-after-hydration `setState`s (disabled
  inline with the reason). CI runs it.

## App Store submission — DONE (Daniel drives, Apple-side)

> **Status check 2026-07-28:** MaxCandela is **live on the Mac App Store**
> (`id6792267034`), 1.0.9 published 2026-07-27, confirmed present in the US, KR
> and GB storefronts via the iTunes lookup API. The web CTAs point at the real
> store URL (`APP_STORE_URL` in `apps/web/lib/site.ts` → hero badge + both
> pricing cards); the remaining ScrollLinks are section jumps, which is correct.
> Nothing in this section is outstanding — it is kept as the record of what the
> first submission required. New versions only need the Archive → Distribute
> steps in "Submitting to the App Store" in `release.md`.

- Xcode project generated (XcodeGen, `apps/macos/project.yml`) — builds &
  archives for the App Store; icon asset catalog, entitlements, GA-secret
  injection all wired. Full Archive steps in the "Submitting to the App
  Store" section above.
- App Store Connect setup — COMPLETE: app record (bundle
  `com.maxcandela.MaxCandela`, SKU `maxcandela-macos-001`), keywords,
  content-rights/age (4+), and everything below:
  - Finish both IAP products: `com.maxcandela.pro.lifetime` ($9.99
    non-consumable) + `com.maxcandela.pro.monthly` ($0.99/mo subscription
    in a "MaxCandela Pro" group) — product IDs must match the code exactly.
  - Set the App Privacy label: **"Usage Data → Analytics, not linked to
    identity"** (NOT "data not collected" — the app sends anonymous GA4).
    Note: adding AdSense to the *website* doesn't change the *app's* label.
  - **Create + upload screenshots**: App Store product screenshots (Mac
    sizes, e.g. 2880×1800) showing the menu-bar toggle + brightness effect,
    AND an IAP review screenshot (the paywall / purchase menu) per product.
  - **Archive & upload**: Xcode → Product → Archive → Distribute App →
    App Store Connect (auto-signing creates the cert + profile — no manual
    certs/`.pkg` needed). CLI `.pkg` + Transporter is the fallback.
  - **Submit for App Review.**

## Gotchas, the long version

The short versions are in `CLAUDE.md`; these carry the dates and measurements.

- **`xcodebuild` registers what it builds with Launch Services**, and since
  the widgets that means a widget provider: a plain Debug or Release build
  anywhere on disk shows up in `pluginkit -m -p com.apple.widgetkit-extension`
  as `com.maxcandela.MaxCandela.Widgets`, i.e. as the store app's widgets,
  from a build that can't open the group. After a build that isn't going to
  be archived: `pluginkit -r <…>.appex`, `lsregister -u <…>.app`, delete the
  product (`scripts/smoke/widget-test-copy.sh` does). Found 2026-12-19.

- **A date saved as seconds since 1970 and read back is not bit-for-bit the
  same** unless it is a whole second, so `==` on a decoded `Date` fails now
  and then. The widget feed compares encoded bytes and the focus check has a
  tolerance; tests that compare what was read with what was written use
  whole seconds (`wholeNow` in `WidgetTests`).

- **The App Store Connect version field is Daniel's to name: "V<version>+<build>"**
  ("V2.1.9+29"), shown to customers verbatim ("V 2.1.6+26"). That is on
  purpose (Daniel, 2026-12-14: "that's what this build should be called") —
  do not "correct" it to the plain `CFBundleShortVersionString`.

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

- **The EDR trigger is drawn at 30 Hz, never at the display's own rate**
  (`MetalRenderer.frameRate`). At 120 Hz the drawables could all stay in use,
  and `nextDrawable()` then waited a whole frame on the main thread every
  frame: 490 of every 500 ms, measured 2026-12-20. Timers and Apple Events
  still ran, so the app looked alive, but `DispatchQueue.main` and every
  main-actor `Task` waited up to 12 s. A heartbeat from a background queue
  (`DispatchQueue.main.async` against `CFRunLoopPerformBlock`) is what showed
  it; `sample` misled, because it attached after the stall.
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
- **A tracking area whose owner is not an NSView/NSResponder** gets plain
  AppKit selectors (`mouseEntered:`), but a bare `@objc func
  mouseEntered(with:)` on an NSObject exports `mouseEnteredWith:` — the
  first hover crashes the app with "unrecognized selector". Write
  `@objc(mouseEntered:)` (and `mouseExited:`, `mouseMoved:`). It shipped to
  the test copy once, in the Extra Dock's grab handle (2026-12-14).
- Gamma changes must never be applied as hard table swaps in a loop — each
  swap reads as screen flicker. Fade via the 30 Hz animator; likewise debounce
  `didChangeScreenParametersNotification` (our own EDR engagement fires it).
- `NSWindow`'s `screen:` initializer variant traps in Swift subclasses on
  newer macOS ("unimplemented initializer") — call the base designated
  `init(contentRect:styleMask:backing:defer:)` with global coordinates instead.
- **`apps/web/public/sw.js` is a kill switch — do not delete it as unused.**
  maxcandela.com was a GoDaddy Website Builder page before GitHub Pages, and
  it registered a Workbox worker at `/sw.js` that browsers kept. While that
  URL was a 404 the worker never updated and served this site's images from
  its own cache: on 2026-12-14 Daniel's Chrome showed the 2026-11-21 menu
  capture after the 29-tools deploy. Ours replaces it, clears its caches and
  unregisters (deployed `1483fa6`; reproduced and checked on localhost with a
  stand-in worker — the first visit after it still shows the old file, the
  next is clean). Nothing on the site registers a worker; keep it that way,
  or the two would fight over the same URL.
- Hydration-mismatch warnings citing `data-*` attributes on `<html>`/`<body>`
  are browser extensions (Grammarly etc.), not bugs — both elements carry
  `suppressHydrationWarning` in the root layout.
