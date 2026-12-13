'use client';

import Link from 'next/link';
import { useEffect, useState } from 'react';
import {
  OPEN_CONSENT_EVENT,
  consentBarApplies,
  readConsent,
  setConsent,
  type ConsentChoice,
} from '@/lib/consent';

/**
 * The cookie bar. Shown on first visit where it applies (a European time
 * zone — see lib/consent.ts for why a guess is enough), and to anyone who
 * clicks "Cookie settings" in the footer. Accept and Reject carry equal
 * weight on purpose: a bright Accept beside a grey Reject is the pattern
 * European regulators fine, and amber is reserved for the site's primary
 * action anyway.
 *
 * Decided after mount only: the static HTML is the same for every visitor,
 * so rendering the bar on the server would flash it for everyone.
 */
export default function ConsentBar() {
  const [open, setOpen] = useState(false);

  useEffect(() => {
    // Browser-only inputs (time zone, localStorage), so after hydration by
    // design — the extra render the rule warns about is the point.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    if (consentBarApplies() && readConsent() === null) setOpen(true);
    const reopen = () => setOpen(true);
    window.addEventListener(OPEN_CONSENT_EVENT, reopen);
    return () => window.removeEventListener(OPEN_CONSENT_EVENT, reopen);
  }, []);

  if (!open) return null;

  const choose = (choice: ConsentChoice) => {
    setConsent(choice);
    setOpen(false);
  };

  return (
    <div className="consent" role="region" aria-label="Cookie choice">
      <p>
        This site uses cookies for Google Analytics and Google ads. You can
        accept them or browse without them. Details in the{' '}
        <Link href="/privacy/">Privacy Policy</Link>.
      </p>
      <div className="consent-actions">
        <button type="button" className="cta cta-secondary" onClick={() => choose('denied')}>
          Reject
        </button>
        <button type="button" className="cta cta-secondary" onClick={() => choose('granted')}>
          Accept
        </button>
      </div>
    </div>
  );
}

/** Footer control that re-opens the bar. */
export function CookieSettingsButton() {
  return (
    <button
      type="button"
      className="footer-button"
      onClick={() => window.dispatchEvent(new Event(OPEN_CONSENT_EVENT))}
    >
      Cookie settings
    </button>
  );
}
