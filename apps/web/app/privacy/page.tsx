import Link from 'next/link';
import type { Metadata } from 'next';
import { pageMetadata } from '@/lib/metadata';
import LegalShell from '@/components/LegalShell';

export const metadata: Metadata = pageMetadata({
  path: '/privacy/',
  title: 'Privacy Policy — MaxCandela',
  description:
    'MaxCandela collects no personal data, and what its tools read on your Mac stays there. Read exactly what the app and website do and don’t collect.',
});

export default function PrivacyPage() {
  return (
    <LegalShell
      path="/privacy/"
      title="Privacy Policy"
      crumb="Privacy"
      updated="December 26, 2026"
    >
      <p>
        MaxCandela is built to collect as little as possible. <strong>The Mac
        app collects no personal data</strong>, and what its tools read on your
        Mac — the screen, your files, calendar, audio or Bluetooth devices —
        stays on your Mac. This
        <strong> website</strong> uses analytics, which can set cookies —
        details below.
      </p>

      <h2>The Mac app</h2>
      <ul>
        <li>Collects no personal information: no name, email, Apple ID, or
          anything typed or displayed on your screen.</li>
        <li>Never transmits your screen content. The brightness boost works
          without reading what is on your display at all. Three optional Pro
          tools do look at the screen, and only when you use them: they need
          the macOS Screen Recording permission, which is requested the first
          time and can be withdrawn in System Settings.
          <em> Copy Text from Screen</em> and <em>Scan QR Code from
          Screen</em> capture only the box you draw, read the text or code in
          it on your Mac with Apple’s on-device recognition, put the result on
          your clipboard and discard the image. <em>Screenshot</em> keeps its
          capture in memory while the markup window is open; it goes to your
          clipboard only if you copy it, to disk only if you save it to a
          file you choose, and is discarded when you close the window.</li>
        <li>Next Meeting reads your upcoming calendar events — after you grant
          Calendar access — to show them in the menu and find a video-call
          link to open. Events are read on your Mac each time the menu opens
          and are not stored or transmitted. With Pro, the Calendar month view
          reads events the same way when you open it, but only if that access
          has already been granted; it never asks for access itself.</li>
        <li>Bluetooth lists the devices paired with your Mac, connects and
          disconnects them when you click, and reads the battery level of
          devices that report one. It uses the macOS Bluetooth permission,
          requested when you click Allow Bluetooth Access… in its menu. Nothing about
          your devices is stored or sent anywhere.</li>
        <li>App Volume changes the volume of individual apps. For each app you
          move off 100%, macOS passes that app’s sound through MaxCandela,
          which plays it at the level you chose; this uses the macOS System
          Audio Recording permission, requested the first time. The sound is
          processed live on your Mac — never recorded, saved or sent — and
          apps you have not adjusted are not touched. MaxCandela never opens
          your microphone for this.</li>
        <li>File Shelf has access only to the files you drop on it, and keeps
          a reference to them so they are still on the shelf after a restart.
          It never changes, moves or deletes those files. Converted images and
          merged PDFs are written as new files only where you choose in the
          Save dialog or folder picker; converted images leave out location
          and camera details unless you switch that off. Screenshot’s Save writes only to the file you pick
          in the save dialog.</li>
        <li>Dim Background Windows asks macOS for the position, size and owning
          app of the windows on screen — not their titles or contents — to
          know where to darken. This is read on your Mac while the tool is on
          and is not stored or sent.</li>
        <li>Extra Dock keeps the list of apps, folders, files and websites you
          add to it on your Mac. For files and folders it keeps a reference,
          as File Shelf does, and never changes them. A website is kept as its
          address only: MaxCandela does not contact the site or fetch its
          icon; your browser opens it when you click. Hide at the Screen Edge
          reads only where the pointer is.</li>
        <li>Shortcuts stores only the names of the shortcuts you add and asks
          the Shortcuts app to run them; MaxCandela does not see what a
          shortcut does.</li>
        <li>Sends a few anonymous usage events (app launched, boost turned
          on/off, trial-ended prompt shown, purchase completed) to Google
          Analytics so we can understand
          how the app is used. These events carry only a random per-install
          identifier that is not linked to you and can be reset by deleting
          the app’s preferences.</li>
        <li>Reports to RevenueCat, a subscription-analytics service, that the
          app was installed, whether its free trial is running or has ended,
          and — if you buy — the App Store’s signed record of that purchase
          (which product, when, and its transaction ID), so we can see how many
          free trials go on to buy. Its requests also carry basic technical
          details: the app and macOS versions, your Mac’s model, your
          preferred languages, and your App Store country. It uses the{' '}
          <em>same</em> random per-install identifier as above (no second
          identifier, still not linked to you). See{' '}
          <a href="https://www.revenuecat.com/privacy">RevenueCat’s Privacy
          Policy</a> for how RevenueCat processes this data.</li>
        <li>AI Usage shows what you have used, spent or have left at the AI services you
          choose to link: OpenAI, Anthropic (Claude), Google (Gemini API),
          Ollama, OpenRouter, DeepSeek and Moonshot (Kimi), and the tokens
          Claude Code used on your Mac. A key you paste is saved in your Mac’s
          Keychain only after that service has accepted it, and is sent only
          to that service’s own API, over HTTPS, to fetch your usage.{' '}
          <em>Ollama on This Mac</em> talks only to Ollama running on your Mac
          and needs no key. <em>Claude Code on This Mac</em> reads Claude
          Code’s own log files in the folder you choose (normally .claude in
          your home folder), on your Mac only, and never changes them.
          MaxCandela writes in that folder only if you turn on{' '}
          <em>Show Plan Limits</em> for a Claude plan: it saves a small script
          there and sets it as Claude Code’s status line in Claude Code’s
          settings file, leaving a status line you already have alone. Claude
          Code then keeps your plan’s 5-hour and weekly limit figures in a
          file beside the script, which MaxCandela reads.{' '}
          <em>Turn Off Plan Limits</em> removes the script, the setting and
          that file. Your figures are shown in the menu and, so that the AI
          Usage widget can show them, the latest ones are kept in a file on
          your Mac. Neither your keys,
          those logs nor your figures are ever sent to us or to anyone else.{' '}
          <em>Unlink</em> deletes the key from your Mac; the key itself keeps
          working at that service until you delete it there.</li>
        <li>Linking the Gemini API signs you in with Google and asks for one
          permission: read-only access to Cloud Monitoring. MaxCandela uses it
          only to read the Gemini API’s request and token counts for the
          Google Cloud project you name, and reads nothing else. The sign-in
          token is kept in your Mac’s Keychain and sent only to Google;{' '}
          <em>Unlink</em> deletes it and revokes MaxCandela’s access, which you
          can also do at{' '}
          <a href="https://myaccount.google.com/connections">Google Account →
          Third-party apps</a>. MaxCandela’s use and transfer of information
          received from Google APIs adheres to the{' '}
          <a href="https://developers.google.com/terms/api-services-user-data-policy">Google
          API Services User Data Policy</a>, including the Limited Use
          requirements.</li>
        <li>Otherwise makes no network connections except to Apple’s App Store
          services for purchases and license verification (handled by Apple’s
          StoreKit framework), to the AI services you link in AI Usage, and
          to the European Central Bank for Currency’s daily exchange rates.
          That last request is a plain download of a public file: the amounts
          and currencies you choose stay on your Mac. It is made only when you
          open Currency, pin a rate to the menu bar or place the Currency
          widget.</li>
        <li>Clipboard tools: the text tools read your clipboard only at the
          moment you choose one, and write the result back to it. Clipboard
          history is off until you turn it on; while on, it keeps the last 15
          pieces of text you copy (200 with Pro) <em>in memory only</em> —
          never sent anywhere, cleared when you quit — and skips anything a
          password manager marks as confidential. Only if you also switch on
          the Pro option <em>Remember After Quit</em> is the history saved, to
          a file inside the app’s own private storage on your Mac; switching
          that option or the history off deletes the file.</li>
        <li>The Sound tool changes which audio device your Mac uses and can
          mute the microphone. It never listens to or records audio.</li>
        <li>The color picker uses the macOS system eyedropper. The app
          receives only the single colour you pick, not an image of your
          screen.</li>
        <li>The system read-out (CPU, memory, disk, battery, local IP address)
          is computed on your Mac and shown in the menu. None of it is
          transmitted.</li>
        <li>The Scratchpad saves what you type in it to a file inside the
          app’s own private storage on your Mac, so it is still there after a
          restart. It is never sent anywhere.</li>
        <li>Breaks counts screen time from the system’s own lock, sleep and
          screen-saver events. It does not watch your keyboard or mouse.</li>
        <li>Hide Desktop Icons draws a copy of your wallpaper from its file,
          or a plain colour; it does not capture the screen.</li>
        <li>Widgets show what the menu shows: your countdowns, the cities you
          chose for World Clock, the exchange rates you chose, which switches
          are on and your AI Usage figures. So that its widgets can show them, MaxCandela keeps these
          in small files on your Mac, in storage shared only by the app and
          its own widgets. The System widget reads CPU, memory, disk and
          battery on your Mac itself, and a click on a widget’s button goes
          to the app on your Mac. None of it is sent anywhere.</li>
        <li>Stores its settings (whether the boost is enabled, trial start
          date, your options, recently picked colours) only on your Mac.</li>
      </ul>

      <h2>Purchases</h2>
      <p>
        All payments are processed by Apple through your Apple Account. We
        never see your payment details, name, or email address. Apple’s
        handling of that data is covered by{' '}
        <a href="https://www.apple.com/legal/privacy/">Apple’s Privacy
        Policy</a>.
      </p>

      <h2>This website</h2>
      <ul>
        <li>Is a static site with no accounts.</li>
        <li>Uses Google Analytics to count visits and understand aggregate
          usage (pages viewed, the demo toggle being used). We configure it
          with IP anonymization and with advertising/personalization signals
          disabled. Google Analytics sets cookies (e.g. <code>_ga</code>) for
          this purpose; see{' '}
          <a href="https://policies.google.com/privacy">Google’s Privacy
          Policy</a> for how Google processes this data.</li>
        <li>Is registered with Google AdSense but currently loads no ad code
          and shows no ads. If ads are switched on later, Google and its
          partners may use
          cookies and similar technologies to serve and personalize ads based on
          your visits to this and other sites. You can review and control ad
          personalization at{' '}
          <a href="https://myadcenter.google.com/">Google My Ad Center</a>, and
          learn how Google uses this data in{' '}
          <a href="https://policies.google.com/technologies/partner-sites">
            Google’s partner-sites policy</a>.</li>
        <li>Asks before using these cookies where the law requires it.
          Visitors in the European Economic Area, the United Kingdom and
          Switzerland start with analytics and ad cookies off, judged by
          Google from your IP address. With them off, Google Analytics sets
          no cookies (it may still send Google basic, cookieless measurements
          of the visit) and ads are not personalized. If your device is set
          to a European time zone, you also see a bar to accept or reject
          them, and the ad code is not loaded at all until you accept. Your
          choice is saved in your browser’s local storage, on this device
          only. Change it at any time with <em>Cookie settings</em> at the
          bottom of every page; choosing Reject there turns the cookies off
          and stops the ad code loading wherever you are.</li>
        <li>The in-browser brightness demo runs entirely on your device —
          nothing about your display or its content is sent anywhere.</li>
        <li>Our hosting provider may keep standard, short-lived server logs
          (such as IP addresses) to operate the service; we do not use them to
          identify anyone.</li>
      </ul>

      <h2>Children</h2>
      <p>
        MaxCandela does not knowingly collect personal data from anyone,
        including children.
      </p>

      <h2>Changes</h2>
      <p>
        If this policy ever changes, we will update this page and the “last
        updated” date above. Material changes will be noted in the app’s
        release notes.
      </p>

      <h2>Contact</h2>
      <p>
        Questions? See our <Link href="/support/">Support page</Link>.
      </p>
    </LegalShell>
  );
}
