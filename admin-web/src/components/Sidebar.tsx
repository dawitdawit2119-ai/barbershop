'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { LogOut, Menu, X } from 'lucide-react';
import { useMemo, useState } from 'react';
import { logout } from '@/lib/api';
import { exitSupportSession, getSession, isSupportSession } from '@/lib/auth';
import { filterNavSections } from '@/lib/nav';
import { useErp } from '@/contexts/ErpContext';

function NavContent({ onNavigate }: { onNavigate?: () => void }) {
  const pathname = usePathname();
  const { context } = useErp();

  const sections = useMemo(
    () => filterNavSections(context?.permissions ?? []),
    [context?.permissions],
  );

  return (
    <nav className="flex flex-1 flex-col gap-7 overflow-y-auto">
      {sections.map((section) => (
        <div key={section.label}>
          <p className="label-caps mb-2.5 px-3">{section.label}</p>
          <div className="flex flex-col gap-1">
            {section.items.map((item) => {
              const active = pathname === item.href;
              const Icon = item.icon;
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  onClick={onNavigate}
                  className={`nav-item ${active ? 'nav-item-active' : 'nav-item-idle'}`}
                >
                  <Icon size={18} strokeWidth={active ? 2.25 : 1.75} />
                  {item.label}
                </Link>
              );
            })}
          </div>
        </div>
      ))}
    </nav>
  );
}

export function Sidebar() {
  const router = useRouter();
  const session = getSession();
  const { context } = useErp();
  const [mobileOpen, setMobileOpen] = useState(false);
  const initial = session?.email?.charAt(0).toUpperCase() ?? 'A';
  const orgName = context?.organization.name ?? 'Barbershop OS';
  const roleName = context?.currentUser.roleName ?? session?.role ?? 'Staff';

  async function onLogout() {
    if (isSupportSession()) {
      exitSupportSession();
      router.replace('/platform/tenants');
      return;
    }
    await logout();
    router.push('/login');
  }

  const sidebarInner = (
    <>
      <div className="mb-10 flex items-center gap-3">
        <div className="flex h-11 w-11 items-center justify-center rounded-2xl bg-brand text-lg font-black text-gray-900 shadow-glow">
          {orgName.charAt(0).toUpperCase()}
        </div>
        <div className="min-w-0">
          <p className="truncate font-display text-sm font-black tracking-wide text-gray-900">{orgName}</p>
          <p className="truncate text-xs text-gray-500">ERP workspace</p>
        </div>
      </div>

      <NavContent onNavigate={() => setMobileOpen(false)} />

      <div className="mt-8 space-y-3 border-t border-gray-200 pt-6">
        <Link
          href="/dashboard/settings"
          onClick={() => setMobileOpen(false)}
          className="group flex items-center gap-3 rounded-2xl bg-gray-50 px-3 py-3 ring-1 ring-gray-200/80 transition-all hover:bg-amber-50/60 hover:ring-amber-300"
        >
          <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-amber-50 font-bold text-brand-dark ring-1 ring-amber-200/60 transition-transform group-hover:scale-105">
            {initial}
          </div>
          <div className="min-w-0 flex-1">
            <p className="truncate text-sm font-semibold text-gray-900 group-hover:text-brand-dark">
              {context?.currentUser.displayName ?? session?.email?.split('@')[0] ?? 'Admin'}
            </p>
            <p className="truncate text-xs text-gray-500">Account settings • {roleName}</p>
          </div>
        </Link>

        <button onClick={onLogout} className="btn-secondary w-full">
          <LogOut size={16} />
          {isSupportSession() ? 'Exit support' : 'Sign out'}
        </button>
      </div>
    </>
  );

  return (
    <>
      <div className="fixed inset-x-0 top-0 z-40 flex items-center justify-between border-b border-gray-200 bg-white/90 px-4 py-3 backdrop-blur-xl lg:hidden">
        <div className="flex items-center gap-2">
          <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-brand text-sm font-black text-gray-900">
            {orgName.charAt(0).toUpperCase()}
          </div>
          <span className="font-display text-sm font-black tracking-wide text-gray-900">{orgName}</span>
        </div>
        <button
          type="button"
          onClick={() => setMobileOpen(true)}
          className="rounded-xl p-2 text-gray-500 hover:bg-gray-100"
          aria-label="Open menu"
        >
          <Menu size={22} />
        </button>
      </div>

      {mobileOpen && (
        <div className="fixed inset-0 z-50 lg:hidden">
          <button
            type="button"
            className="absolute inset-0 bg-gray-900/20 backdrop-blur-sm"
            onClick={() => setMobileOpen(false)}
            aria-label="Close menu"
          />
          <aside className="absolute inset-y-0 left-0 flex w-72 flex-col border-r border-gray-200 bg-white p-5 animate-slide-up">
            <button
              type="button"
              onClick={() => setMobileOpen(false)}
              className="mb-4 self-end rounded-xl p-1.5 text-gray-400 hover:bg-gray-100"
              aria-label="Close"
            >
              <X size={20} />
            </button>
            {sidebarInner}
          </aside>
        </div>
      )}

      <aside className="sticky top-0 hidden h-screen w-72 shrink-0 flex-col overflow-y-auto border-r border-gray-200 bg-white p-5 lg:flex">
        {sidebarInner}
      </aside>
    </>
  );
}

