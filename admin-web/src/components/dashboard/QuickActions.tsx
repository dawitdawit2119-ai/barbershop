'use client';

import Link from 'next/link';
import { ArrowUpRight } from 'lucide-react';
import { filterNavSections } from '@/lib/nav';
import { useErp } from '@/contexts/ErpContext';

export function QuickActions() {
  const { context } = useErp();
  const permissions = context?.permissions ?? [];
  const shortcuts = filterNavSections(permissions)
    .flatMap((s) => s.items)
    .filter((item) => item.href !== '/dashboard')
    .slice(0, 6);

  if (shortcuts.length === 0) return null;

  return (
    <div className="card">
      <p className="label-caps mb-4">Quick actions</p>
      <div className="grid gap-2 sm:grid-cols-2">
        {shortcuts.map((item) => {
          const Icon = item.icon;
          return (
            <Link
              key={item.href}
              href={item.href}
              className="group flex items-center justify-between rounded-2xl border border-gray-200 bg-gray-50/80 px-4 py-3 transition-all hover:border-amber-200 hover:bg-amber-50/50"
            >
              <span className="flex items-center gap-3 text-sm font-semibold text-gray-800">
                <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-white text-brand-dark ring-1 ring-gray-200/80 transition-transform group-hover:scale-105">
                  <Icon size={16} />
                </span>
                {item.label}
              </span>
              <ArrowUpRight
                size={14}
                className="text-gray-400 transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5 group-hover:text-brand-dark"
              />
            </Link>
          );
        })}
      </div>
    </div>
  );
}
