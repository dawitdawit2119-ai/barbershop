'use client';

import Link from 'next/link';
import { ArrowUpRight, MapPin, Users } from 'lucide-react';
import type { BranchOverview } from '@/lib/types';
import { Badge } from '@/components/ui/Badge';
import { UtilizationRing } from './UtilizationRing';

export function BranchPerformanceCard({
  branch,
  rank,
  maxRevenue,
}: {
  branch: BranchOverview;
  rank: number;
  maxRevenue: number;
}) {
  const utilization = branch.chairsCount
    ? Math.min(100, ((branch.queueSize + branch.completedToday) / branch.chairsCount) * 100)
    : 0;
  const revenueShare = maxRevenue > 0 ? (branch.todayRevenueEtb / maxRevenue) * 100 : 0;
  const isLeader = rank === 1;

  return (
    <Link
      href="/dashboard/live"
      className={`branch-card card-interactive group block ${
        isLeader ? 'border-brand/40 bg-gradient-to-br from-amber-50/50 to-white ring-1 ring-brand/20' : ''
      }`}
      style={{ animationDelay: `${rank * 60}ms` }}
    >
      {isLeader && (
        <span className="mb-4 inline-block rounded-full bg-brand px-2.5 py-0.5 text-[10px] font-bold uppercase tracking-wider text-gray-900">
          Top branch
        </span>
      )}

      <div className={`flex items-start justify-between gap-4 ${isLeader ? '' : ''}`}>
        <div className="min-w-0 flex-1">
          <p className="label-caps">{branch.area}</p>
          <h3 className="mt-1 truncate font-display text-lg font-bold text-gray-900">{branch.name}</h3>
          <p className="mt-2 flex items-center gap-3 text-xs text-gray-500">
            <span className="inline-flex items-center gap-1">
              <MapPin size={12} />
              {branch.chairsCount} chairs
            </span>
            <span className="inline-flex items-center gap-1">
              <Users size={12} />
              {branch.appointmentsToday} appts
            </span>
          </p>
        </div>
        <UtilizationRing value={utilization} size={68} stroke={5} label="busy" />
      </div>

      <div className="mt-6 space-y-3">
        <div>
          <div className="mb-1.5 flex items-center justify-between text-xs">
            <span className="text-gray-500">Today&apos;s revenue</span>
            <span className="font-semibold text-brand-dark">{branch.todayRevenueEtb.toLocaleString()} ETB</span>
          </div>
          <div className="h-1.5 overflow-hidden rounded-full bg-gray-100">
            <div
              className="h-full rounded-full bg-brand transition-all duration-700"
              style={{ width: `${Math.max(revenueShare, 8)}%` }}
            />
          </div>
        </div>

        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            {branch.queueSize > 0 ? (
              <Badge variant="warning" pulse>
                {branch.queueSize} in queue
              </Badge>
            ) : (
              <Badge variant="success">Queue clear</Badge>
            )}
            <span className="text-xs text-gray-500">{branch.completedToday} done</span>
          </div>
          <span className="flex items-center gap-1 text-xs font-semibold text-gray-400 transition-colors group-hover:text-brand-dark">
            Live floor
            <ArrowUpRight size={14} />
          </span>
        </div>
      </div>
    </Link>
  );
}
