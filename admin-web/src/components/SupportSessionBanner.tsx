'use client';

import { useRouter } from 'next/navigation';
import { ShieldAlert } from 'lucide-react';
import { exitSupportSession, getSupportMeta, isSupportSession } from '@/lib/auth';
import { useEffect, useState } from 'react';

export function SupportSessionBanner() {
  const router = useRouter();
  const [visible, setVisible] = useState(false);
  const [targetEmail, setTargetEmail] = useState('');
  const [impersonatorEmail, setImpersonatorEmail] = useState('');
  const [expiresLabel, setExpiresLabel] = useState('');

  useEffect(() => {
    if (!isSupportSession()) {
      setVisible(false);
      return;
    }
    const meta = getSupportMeta();
    setVisible(true);
    setTargetEmail(meta?.targetEmail ?? '');
    setImpersonatorEmail(meta?.impersonatorEmail ?? '');
    if (meta?.startedAt && meta.expiresInMinutes) {
      const ends = new Date(meta.startedAt).getTime() + meta.expiresInMinutes * 60_000;
      const mins = Math.max(0, Math.round((ends - Date.now()) / 60_000));
      setExpiresLabel(`~${mins}m left`);
    }
  }, []);

  if (!visible) return null;

  function onExit() {
    exitSupportSession();
    router.replace('/platform/tenants');
    router.refresh();
  }

  return (
    <div
      role="status"
      className="sticky top-0 z-50 flex flex-wrap items-center justify-between gap-3 border-b border-amber-300/80 bg-amber-50 px-4 py-2.5 text-sm text-amber-950 lg:px-10"
    >
      <div className="flex min-w-0 items-start gap-2.5">
        <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0 text-amber-700" aria-hidden />
        <div className="min-w-0">
          <p className="font-semibold">
            Support session{targetEmail ? ` as ${targetEmail}` : ''}
          </p>
          <p className="text-amber-900/80">
            Viewing this tenant as staff
            {impersonatorEmail ? ` · started by ${impersonatorEmail}` : ''}
            {expiresLabel ? ` · ${expiresLabel}` : ''}. Changes apply to the live org.
          </p>
        </div>
      </div>
      <button type="button" onClick={onExit} className="btn-secondary shrink-0 border-amber-300 bg-white hover:bg-amber-100">
        Exit to platform
      </button>
    </div>
  );
}
