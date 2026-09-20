'use client';

import { CalendarCheck, Clock, Scissors, TrendingUp, Users } from 'lucide-react';
import { api } from '@/lib/api';
import { BranchPerformanceCard } from '@/components/dashboard/BranchPerformanceCard';
import { CommandHero } from '@/components/dashboard/CommandHero';
import { KpiStrip } from '@/components/dashboard/KpiStrip';
import { LiveSnapshot } from '@/components/dashboard/LiveSnapshot';
import { QuickActions } from '@/components/dashboard/QuickActions';
import { ErrorBanner } from '@/components/ui/ErrorBanner';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { useFetch } from '@/hooks/useFetch';

export default function OverviewPage() {
  const { data, loading, error } = useFetch(() => api.overview(), []);

  if (loading) return <LoadingGrid cards={4} variant="bento" />;
  if (error) return <ErrorBanner message={error} />;
  if (!data) return null;

  const sorted = [...data.branches].sort((a, b) => b.todayRevenueEtb - a.todayRevenueEtb);
  const maxRevenue = sorted[0]?.todayRevenueEtb ?? 1;
  const totalQueue = data.branches.reduce((s, b) => s + b.queueSize, 0);
  const totalCompleted = data.branches.reduce((s, b) => s + b.completedToday, 0);
  const totalChairs = data.branches.reduce((s, b) => s + b.chairsCount, 0);
  const busiest = [...data.branches].sort((a, b) => b.queueSize - a.queueSize)[0];
  const queueAlert =
    busiest && busiest.queueSize > 0 ? { branch: busiest.name, count: busiest.queueSize } : null;

  return (
    <div className="animate-fade-in">
      <CommandHero
        totalRevenue={data.totalRevenueEtb}
        totalBookings={data.totalBookings}
        branchCount={data.branches.length}
        queueAlert={queueAlert}
      />

      <KpiStrip
        items={[
          {
            label: 'Network revenue',
            value: `${data.totalRevenueEtb.toLocaleString()} ETB`,
            hint: 'All branches · today',
            icon: TrendingUp,
            accent: 'brand',
          },
          {
            label: 'Appointments',
            value: data.totalBookings.toLocaleString(),
            hint: 'Scheduled today',
            icon: CalendarCheck,
            accent: 'sky',
          },
          {
            label: 'Completed cuts',
            value: totalCompleted.toLocaleString(),
            hint: 'Finished services',
            icon: Scissors,
            accent: 'emerald',
          },
          {
            label: 'Queue pressure',
            value: totalQueue.toLocaleString(),
            hint: `${totalChairs} chairs across network`,
            icon: Users,
            accent: 'amber',
          },
        ]}
      />

      <div className="mb-8 grid gap-6 xl:grid-cols-12">
        <div className="xl:col-span-7">
          <div className="mb-5 flex items-end justify-between gap-4">
            <div>
              <h2 className="page-section-title">Branch performance</h2>
              <p className="page-section-sub">Ranked by today&apos;s revenue</p>
            </div>
            <span className="hidden items-center gap-1.5 rounded-full border border-gray-200 bg-white px-3 py-1 text-xs text-gray-500 sm:inline-flex">
              <Clock size={12} />
              Updates on refresh
            </span>
          </div>
          <div className="grid gap-4 md:grid-cols-2">
            {sorted.map((branch, i) => (
              <BranchPerformanceCard
                key={branch.id}
                branch={branch}
                rank={i + 1}
                maxRevenue={maxRevenue}
              />
            ))}
          </div>
        </div>

        <div className="space-y-6 xl:col-span-5">
          <LiveSnapshot />
          <QuickActions />
        </div>
      </div>
    </div>
  );
}
