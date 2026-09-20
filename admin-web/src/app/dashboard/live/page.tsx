'use client';

import { useCallback, useEffect, useState } from 'react';
import { Activity, Clock, MoreVertical, RefreshCw, Users, Zap } from 'lucide-react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { StatCard } from '@/components/StatCard';
import { Badge } from '@/components/ui/Badge';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import type { LiveShopStatus } from '@/lib/types';

export default function LiveShopPage() {
  const { selectedBranchId } = useErp();
  const [live, setLive] = useState<LiveShopStatus | null>(null);
  const [loading, setLoading] = useState(true);
  const [menuOpen, setMenuOpen] = useState<string | null>(null);

  const load = useCallback(() => {
    if (!selectedBranchId) return;
    setLoading(true);
    api
      .liveShop(selectedBranchId)
      .then(setLive)
      .catch(console.error)
      .finally(() => setLoading(false));
  }, [selectedBranchId]);

  useEffect(() => {
    load();
    const id = setInterval(load, 15000);
    return () => clearInterval(id);
  }, [load]);

  async function updateQueue(queueId: string, status: string) {
    setMenuOpen(null);
    await api.updateQueueStatus(queueId, status);
    load();
  }

  if (!selectedBranchId) return <div className="card text-gray-500">Select a branch to view live floor data.</div>;
  if (loading && !live) return <LoadingGrid cards={3} variant="bento" />;
  if (!live) return null;

  const utilization = live.totalChairs ? Math.round((live.activeChairs / live.totalChairs) * 100) : 0;

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Activity}
        title={`${live.branchName} — Live Floor`}
        subtitle="Real-time chair status and walk-in queue"
        badge={<Badge variant="brand" pulse>Live</Badge>}
        action={
          <button type="button" onClick={load} className="btn-secondary">
            <RefreshCw size={16} />
            Refresh
          </button>
        }
      />

      <div className="mb-8 grid gap-4 sm:grid-cols-3">
        <StatCard icon={Users} label="Utilization" value={`${utilization}%`} hint={`${live.activeChairs}/${live.totalChairs} chairs`} accent="blue" />
        <StatCard label="Today's Revenue" value={`${live.todayRevenueEtb.toLocaleString()} ETB`} accent="brand" />
        <StatCard icon={Zap} label="Completed" value={String(live.completedToday)} hint="Services done today" accent="green" />
      </div>

      <div className="grid gap-6 xl:grid-cols-5">
        <section className="xl:col-span-3">
          <h2 className="page-section-title mb-4">Barbers on floor</h2>
          <div className="grid gap-4 sm:grid-cols-2">
            {live.barbers.map((b) => {
              const cutting = b.currentStatus === 'CUTTING';
              return (
                <div
                  key={b.barberId}
                  className={`card ${cutting ? 'border-emerald-200 bg-emerald-50/40' : ''}`}
                >
                  <p className="font-display text-lg font-bold text-gray-900">{b.name}</p>
                  <Badge variant={cutting ? 'success' : 'neutral'}>{b.currentStatus}</Badge>
                  {b.currentCustomerName && (
                    <p className="mt-2 text-sm text-gray-500">With {b.currentCustomerName}</p>
                  )}
                </div>
              );
            })}
          </div>
        </section>

        <section className="xl:col-span-2">
          <h2 className="page-section-title mb-4 flex items-center gap-2">
            <Clock size={18} className="text-brand-dark" />
            Queue
          </h2>
          {live.queue.length === 0 ? (
            <div className="card text-gray-500">No one waiting</div>
          ) : (
            <div className="space-y-3">
              {live.queue.map((q) => (
                <div key={q.id} className="card flex items-center justify-between !p-4">
                  <div>
                    <p className="font-semibold text-gray-900">
                      #{q.queueNumber} {q.customerName}
                    </p>
                    <p className="text-xs text-gray-500">
                      {q.status} · ~{q.estimatedWaitMinutes} min
                    </p>
                  </div>
                  <PermissionGate permission="queue.manage">
                    <div className="relative">
                      <button
                        type="button"
                        className="rounded-lg p-2 text-gray-500 hover:bg-gray-100"
                        onClick={() => setMenuOpen(menuOpen === q.id ? null : q.id)}
                      >
                        <MoreVertical size={16} />
                      </button>
                      {menuOpen === q.id && (
                        <div className="absolute right-0 z-10 min-w-[140px] rounded-xl border border-gray-200 bg-white py-1 shadow-float">
                          {['NOTIFIED', 'IN_CHAIR', 'COMPLETED', 'CANCELLED'].map((s) => (
                            <button
                              key={s}
                              type="button"
                              className="block w-full px-3 py-2 text-left text-xs text-gray-700 hover:bg-gray-50"
                              onClick={() => updateQueue(q.id, s)}
                            >
                              {s.replace('_', ' ')}
                            </button>
                          ))}
                        </div>
                      )}
                    </div>
                  </PermissionGate>
                </div>
              ))}
            </div>
          )}
        </section>
      </div>
    </div>
  );
}
