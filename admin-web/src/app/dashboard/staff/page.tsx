'use client';

import { TrendingUp, Users } from 'lucide-react';
import { useMemo } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { useErp } from '@/contexts/ErpContext';
import { useFetch } from '@/hooks/useFetch';

export default function StaffPage() {
  const { selectedBranchId } = useErp();
  const start = new Date(Date.now() - 30 * 86400000).toISOString();
  const end = new Date(Date.now() + 86400000).toISOString();

  const barbersKey = selectedBranchId ?? 'none';

  const { data: barbers, loading: barbersLoading } = useFetch(
    () => (selectedBranchId ? api.adminBarbers(selectedBranchId) : Promise.resolve([])),
    [barbersKey],
  );

  const barberIds = useMemo(() => (barbers ?? []).map((b) => b.id).join(','), [barbers]);

  const { data: payouts, loading: payoutsLoading } = useFetch(
    () =>
      barbers && barbers.length > 0
        ? Promise.all(barbers.map((b) => api.staffPayout(b.id, start, end)))
        : Promise.resolve([]),
    [barberIds, start, end],
  );

  const loading = barbersLoading || payoutsLoading;

  if (!selectedBranchId) return <div className="card text-gray-500">Select a branch to view staff economics.</div>;
  if (loading) return <LoadingGrid cards={3} variant="bento" />;
  if (!payouts) return null;

  const totalPayout = payouts.reduce((s, p) => s + p.calculatedPayout, 0);
  const totalRevenue = payouts.reduce((s, p) => s + p.totalRevenueGenerated, 0);

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Users}
        title="Staff Economics"
        subtitle="30-day compensation breakdown for all barbers in the selected branch"
        badge={<Badge variant="brand">{totalPayout.toLocaleString()} ETB total payout</Badge>}
      />

      <div className="mb-8 grid gap-4 sm:grid-cols-2">
        <div className="card border-l-4 border-l-brand">
          <p className="label-caps">Total payout</p>
          <p className="stat-value-brand mt-2">{totalPayout.toLocaleString()} ETB</p>
        </div>
        <div className="card border-l-4 border-l-emerald-500">
          <p className="label-caps">Revenue generated</p>
          <p className="stat-value mt-2">{totalRevenue.toLocaleString()} ETB</p>
          <p className="mt-1 flex items-center gap-1 text-sm text-gray-500">
            <TrendingUp size={14} className="text-emerald-600" />
            Team contribution
          </p>
        </div>
      </div>

      <div className="flex gap-4 overflow-x-auto pb-2">
        {payouts.map((p) => {
          const share = p.totalRevenueGenerated
            ? Math.round((p.calculatedPayout / p.totalRevenueGenerated) * 100)
            : 0;
          return (
            <div key={p.barberName} className="card min-w-[280px] border-t-4 border-t-brand">
              <div className="flex h-14 w-14 items-center justify-center rounded-2xl bg-amber-50 font-display text-2xl font-black text-brand-dark ring-1 ring-amber-200/60">
                {p.barberName.charAt(0)}
              </div>
              <h3 className="mt-4 font-display text-xl font-bold text-gray-900">{p.barberName}</h3>
              <Badge variant="neutral">{p.compensationType}</Badge>
              <p className="mt-4 font-display text-3xl font-extrabold text-brand-dark">
                {p.calculatedPayout.toLocaleString()} <span className="text-base font-semibold text-gray-500">ETB</span>
              </p>
              <p className="text-sm text-gray-500">Share {share}%</p>
            </div>
          );
        })}
      </div>
    </div>
  );
}
