import Link from 'next/link';
import { CookieSettingsButton } from '@/components/ConsentBar';
import { APP_STORE_URL, DEVELOPER_NAME } from '@/lib/site';

/**
 * Shared footer with the legal/support links every page needs. App Store
 * Connect requires public Privacy Policy and Support URLs; subscriptions
 * additionally require Terms of Use.
 *
 * Internal links use next/link (client-side navigation) so the root layout —
 * and with it the playing boost video — persists across page changes.
 */
export default function SiteFooter() {
  return (
    <footer className="footer">
      <Link href="/" aria-label="MaxCandela home">
        <img className="footer-logo" src="/brand.png" alt="MaxCandela logo" width={44} height={44} />
      </Link>
      <nav className="footer-links">
        <Link href="/how-it-works/">How it works</Link>
        <Link href="/xdr-brightness-measurements/">Measurements</Link>
        <Link href="/macbook-pro-screen-dim/">Screen too dim?</Link>
        <Link href="/make-mac-screen-darker/">Darker than lowest</Link>
        <Link href="/keep-mac-awake/">Keep a Mac awake</Link>
        <Link href="/betterdisplay-alternative/">vs BetterDisplay</Link>
        <Link href="/vivid-alternative/">vs Vivid</Link>
        <Link href="/brightintosh-alternative/">vs BrightIntosh</Link>
        <Link href="/about/">About</Link>
        <Link href="/privacy/">Privacy Policy</Link>
        <Link href="/terms/">Terms of Use</Link>
        <Link href="/support/">Support</Link>
        {/* The store listing's only inbound link used to be the home page.
            In the footer it appears on all five routes at once — including
            /support/, which users reach from the app's Legal ▸ Get Support
            menu and previously had no path back to the store. */}
        <a href={APP_STORE_URL}>Mac App Store</a>
        <CookieSettingsButton />
      </nav>
      <p>
        MaxCandela by {DEVELOPER_NAME} · not affiliated with Apple Inc. · “MacBook Pro” and
        “Liquid Retina XDR” are trademarks of Apple Inc.
      </p>
    </footer>
  );
}
