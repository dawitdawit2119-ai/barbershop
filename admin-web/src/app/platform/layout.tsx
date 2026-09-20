'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { Building2, LogOut, ScrollText, Shield } from 'lucide-react';
import { useEffect, useState } from 'react';
import { logout } from '@/lib/api';
import { getSession, isSupportSession } from '@/lib/auth';

export default function PlatformLayout({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  const [ready, setReady] = useState(false);
  const session = getSession();

  useEffect(() => {
    const s = getSession();
    if (!s) {
      router.replace('/login');
      return;
    }
    if (isSupportSession()) {
      router.replace('/dashboard');
      return;
    }
    if (s.role !== 'SUPER_ADMIN') {
      router.replace('/dashboard');
      return;
    }
    setReady(true);
  }, [router]);

  async function onLogout() {
    await logout();
    router.push('/login');
  }

  if (!ready) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-surface-canvas">
        <p className="text-sm text-gray-500">Loading platform console…</p>
      </div>
    );
  }

  return (
    <div className="flex min-h-screen bg-surface-canvas">
      <aside className="flex w-64 shrink-0 flex-col border-r border-gray-200 bg-white p-5">
        <div className="mb-8 flex items-center gap-3">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-gray-900 text-brand">
            <Shield size={20} />
          </div>
          <div>
            <p className="font-display text-sm font-black">Platform Admin</p>
            <p className="text-xs text-gray-500">Tenant management</p>
          </div>
        </div>

        <nav className="flex flex-1 flex-col gap-1">
          <Link
            href="/platform/tenants"
            className={`flex items-center gap-2 rounded-xl px-3 py-2.5 text-sm font-medium ${
              pathname.startsWith('/platform/tenants')
                ? 'bg-gray-900 text-white'
                : 'text-gray-600 hover:bg-gray-50'
            }`}
          >
            <Building2 size={18} />
            Tenants
          </Link>
          <Link
            href="/platform/audit"
            className={`flex items-center gap-2 rounded-xl px-3 py-2.5 text-sm font-medium ${
              pathname.startsWith('/platform/audit')
                ? 'bg-gray-900 text-white'
                : 'text-gray-600 hover:bg-gray-50'
            }`}
          >
            <ScrollText size={18} />
            Audit log
          </Link>
        </nav>

        <div className="mt-auto space-y-3 border-t border-gray-100 pt-4">
          <p className="truncate text-xs text-gray-500">{session?.email}</p>
          <button type="button" onClick={onLogout} className="btn-secondary w-full">
            <LogOut size={16} />
            Sign out
          </button>
        </div>
      </aside>

      <main className="flex-1 overflow-auto p-6 lg:p-10">
        <div className="mx-auto max-w-6xl">{children}</div>
      </main>
    </div>
  );
}
