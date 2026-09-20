'use client';

import { useEffect } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import { AmbientBackground } from '@/components/AmbientBackground';
import { BranchSelector } from '@/components/BranchSelector';
import { Sidebar } from '@/components/Sidebar';
import { SupportSessionBanner } from '@/components/SupportSessionBanner';
import { ErpProvider, useErp } from '@/contexts/ErpContext';
import { getSession, isSupportSession } from '@/lib/auth';

function DashboardShell({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const { loading, error, context } = useErp();
  const isOverview = pathname === '/dashboard';

  return (
    <div className="relative flex min-h-screen flex-col bg-surface-canvas">
      <SupportSessionBanner />
      <div className="relative flex min-h-0 flex-1">
        <AmbientBackground />
        <Sidebar />
        <main className="flex-1 overflow-auto px-4 pb-12 pt-16 lg:px-10 lg:py-10">
          <div className="mx-auto max-w-7xl">
            {!isOverview && (
              <div className="mb-8 flex flex-wrap items-center justify-between gap-4 animate-slide-up">
                <div>
                  <p className="label-caps">{context?.organization.name ?? 'Organization'}</p>
                  <p className="mt-1 text-sm text-gray-500">{context?.currentUser.roleName ?? 'Staff'} workspace</p>
                </div>
                <div className="relative">
                  <BranchSelector />
                </div>
              </div>
            )}

            {loading ? (
              <div className="flex min-h-[50vh] flex-col items-center justify-center gap-4">
                <div className="relative h-12 w-12">
                  <div className="absolute inset-0 animate-spin rounded-full border-2 border-amber-200 border-t-brand" />
                </div>
                <p className="text-sm text-gray-500">Loading workspace…</p>
              </div>
            ) : error ? (
              <div className="card border-red-200 bg-red-50 p-6 text-red-700">{error}</div>
            ) : (
              children
            )}
          </div>
        </main>
      </div>
    </div>
  );
}

export default function DashboardLayout({ children }: { children: React.ReactNode }) {
  const router = useRouter();

  useEffect(() => {
    const session = getSession();
    if (!session) {
      router.replace('/login');
      return;
    }
    if (session.role === 'SUPER_ADMIN' && !isSupportSession()) {
      router.replace('/platform/tenants');
    }
  }, [router]);

  return (
    <ErpProvider>
      <DashboardShell>{children}</DashboardShell>
    </ErpProvider>
  );
}
