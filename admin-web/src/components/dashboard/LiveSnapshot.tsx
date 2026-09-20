'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { Activity, ArrowUpRight } from 'lucide-react';
import { api } from '@/lib/api';
import { useErp } from '@/contexts/ErpContext';
import { Badge } from '@/components/ui/Badge';

export function LiveSnapshot() {
  const { selectedBranchId, context } = useErp();
  const canLive = context?.permissions.includes('live.view') ?? false;
  const [snapshot, setSnapshot] = useState<{
    branchName: string;
    activeChairs: number;
    totalChairs: number;
    queueSize: number;
    revenue: number;
  } | null>(null);

  useEffect(() => {
    if (!selectedBranchId || !canLive) return;
    let cancelled = false;

    api
      .liveShop(selectedBranchId)
      .then((live) => {
        if (cancelled) return;
        setSnapshot({
          branchName: live.branchName,
          activeChairs: live.activeChairs,
          totalChairs: live.totalChairs,
          queueSize: live.queue.length,
          revenue: live.todayRevenueEtb,
        });
      })
      .catch(() => {});

    return () => {
      cancelled = true;
    };
  }, [selectedBranchId, canLive]);

  if (!canLive || !snapshot) {
    return (
      <div className="card flex min-h-[220px] flex-col items-center justify-center text-center">
        <Activity className="mb-3 text-gray-400" size={28} />
        <p className="text-sm text-gray-500">Select a branch to preview live floor</p>
      </div>
    );
  }

  const branchLabel = context?.branches.find((b) => b.id === selectedBranchId)?.name ?? snapshot.branchName;

  return (
    <div className="card border-emerald-200/60 bg-gradient-to-br from-emerald-50/40 to-white">
      <div className="flex items-start justify-between">
        <div>
          <p className="label-caps text-emerald-700">Live snapshot</p>
          <h3 className="mt-1 font-display text-lg font-bold text-gray-900">{branchLabel}</h3>
        </div>
        <Badge variant="success" pulse>
          Live
        </Badge>
      </div>

      <div className="mt-6 grid grid-cols-3 gap-3">
        {[
          { label: 'Chairs', value: `${snapshot.activeChairs}/${snapshot.totalChairs}` },
          { label: 'Queue', value: String(snapshot.queueSize), accent: true },
          { label: 'Revenue', value: snapshot.revenue.toLocaleString() },
        ].map((cell) => (
          <div key={cell.label} className="rounded-2xl border border-gray-200/80 bg-white p-3 text-center">
            <p className="text-[10px] font-semibold uppercase tracking-wider text-gray-500">{cell.label}</p>
            <p className={`mt-1 font-display text-xl font-bold ${cell.accent ? 'text-amber-700' : 'text-gray-900'}`}>
              {cell.value}
            </p>
          </div>
        ))}
      </div>

      <Link
        href="/dashboard/live"
        className="mt-5 flex items-center justify-center gap-2 rounded-2xl border border-emerald-200 bg-emerald-50 py-2.5 text-sm font-semibold text-emerald-800 transition-colors hover:bg-emerald-100"
      >
        Open live floor
        <ArrowUpRight size={14} />
      </Link>
    </div>
  );
}
