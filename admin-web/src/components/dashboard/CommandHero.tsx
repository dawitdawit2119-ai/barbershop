'use client';

import { useEffect, useState } from 'react';
import { Sparkles, Zap } from 'lucide-react';
import { BranchSelector } from '@/components/BranchSelector';
import { useErp } from '@/contexts/ErpContext';
import { Badge } from '@/components/ui/Badge';

function useLiveClock() {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const id = setInterval(() => setNow(new Date()), 1000);
    return () => clearInterval(id);
  }, []);
  return now;
}

export function CommandHero({
  totalRevenue,
  totalBookings,
  branchCount,
  queueAlert,
}: {
  totalRevenue: number;
  totalBookings: number;
  branchCount: number;
  queueAlert?: { branch: string; count: number } | null;
}) {
  const { context } = useErp();
  const now = useLiveClock();
  const hour = now.getHours();
  const greeting = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';
  const name = context?.currentUser.displayName ?? context?.currentUser.email?.split('@')[0] ?? 'Admin';

  const time = now.toLocaleTimeString('en-ET', { hour: '2-digit', minute: '2-digit' });
  const date = now.toLocaleDateString('en-ET', { weekday: 'long', month: 'short', day: 'numeric' });

  return (
    <section className="command-hero relative mb-8 overflow-hidden p-6 sm:p-8 lg:p-10">
      <div className="command-hero-grid pointer-events-none absolute inset-0 opacity-60" />

      <div className="relative mb-6 flex flex-wrap items-center justify-end gap-3">
        <BranchSelector />
      </div>

      <div className="relative grid gap-8 lg:grid-cols-12 lg:items-end">
        <div className="lg:col-span-7">
          <div className="mb-4 flex flex-wrap items-center gap-3">
            <Badge variant="brand">
              <span className="inline-flex items-center gap-1.5">
                <Sparkles size={12} />
                Overview
              </span>
            </Badge>
            {queueAlert ? (
              <Badge variant="warning" pulse>
                {queueAlert.branch}: {queueAlert.count} waiting
              </Badge>
            ) : (
              <Badge variant="success">All queues clear</Badge>
            )}
          </div>

          <p className="label-caps text-brand-dark">{context?.organization.name}</p>
          <h1 className="mt-2 font-display text-3xl font-black tracking-tight text-gray-900 sm:text-4xl">
            {greeting}, {name}
          </h1>
          <p className="mt-3 max-w-xl text-sm leading-relaxed text-gray-600">
            Today&apos;s pulse across {branchCount} branch{branchCount === 1 ? '' : 'es'} — revenue, bookings, and floor pressure.
          </p>

          <div className="mt-6 inline-flex items-center gap-4 rounded-2xl border border-gray-200 bg-white/80 px-4 py-2.5 backdrop-blur-sm">
            <span className="font-display text-2xl font-bold tabular-nums text-gray-900">{time}</span>
            <span className="h-8 w-px bg-gray-200" />
            <span className="text-sm text-gray-500">{date}</span>
          </div>
        </div>

        <div className="lg:col-span-5">
          <div className="hero-metric">
            <div className="flex items-start justify-between">
              <div>
                <p className="label-caps text-brand-dark">Today&apos;s network revenue</p>
                <p className="mt-2 font-display text-4xl font-black tracking-tight text-gray-900 sm:text-5xl">
                  {totalRevenue.toLocaleString()}
                  <span className="ml-2 text-lg font-bold text-gray-500">ETB</span>
                </p>
              </div>
              <div className="flex h-12 w-12 items-center justify-center rounded-2xl bg-amber-50 text-brand-dark ring-1 ring-amber-200/60">
                <Zap size={22} />
              </div>
            </div>
            <div className="mt-6 grid grid-cols-2 gap-3 border-t border-gray-100 pt-5">
              <div>
                <p className="text-xs text-gray-500">Bookings today</p>
                <p className="mt-1 font-display text-2xl font-bold text-gray-900">{totalBookings}</p>
              </div>
              <div>
                <p className="text-xs text-gray-500">Active branches</p>
                <p className="mt-1 font-display text-2xl font-bold text-gray-900">{branchCount}</p>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
