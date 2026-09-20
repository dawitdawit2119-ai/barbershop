'use client';

import { MessageSquare } from 'lucide-react';
import { useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import { useFetch } from '@/hooks/useFetch';
import type { ReviewSummary } from '@/lib/types';

export default function ReviewsPage() {
  const { selectedBranchId, can } = useErp();
  const [tab, setTab] = useState<'all' | 'pending'>('all');

  const { data: reviews, loading, reload } = useFetch(
    () =>
      selectedBranchId
        ? tab === 'pending' && can('reviews.moderate')
          ? api.pendingReviews(selectedBranchId)
          : api.branchReviews(selectedBranchId)
        : Promise.resolve([] as ReviewSummary[]),
    [selectedBranchId, tab],
  );

  async function respond(review: ReviewSummary) {
    const text = prompt('Owner response:');
    if (!text?.trim()) return;
    await api.respondReview(review.id, text.trim());
    reload();
  }

  async function moderate(review: ReviewSummary, status: 'APPROVED' | 'HIDDEN') {
    await api.moderateReview(review.id, status);
    reload();
  }

  if (!selectedBranchId) return <div className="card text-gray-500">Select a branch to view reviews.</div>;
  if (loading) return <LoadingGrid cards={2} variant="bento" />;

  const pendingCount = (reviews ?? []).filter((r) => r.status === 'PENDING').length;

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={MessageSquare}
        title="Customer Reviews"
        subtitle="Moderate pending reviews and respond to feedback"
        badge={pendingCount > 0 ? <Badge variant="warning">{pendingCount} pending</Badge> : undefined}
      />

      <PermissionGate permission="reviews.moderate">
        <div className="tab-pills mb-6">
          <button type="button" className={`tab-pill ${tab === 'all' ? 'tab-pill-active' : ''}`} onClick={() => setTab('all')}>
            All reviews
          </button>
          <button type="button" className={`tab-pill ${tab === 'pending' ? 'tab-pill-active' : ''}`} onClick={() => setTab('pending')}>
            Pending moderation
          </button>
        </div>
      </PermissionGate>

      <div className="space-y-4">
        {(reviews ?? []).map((r) => (
          <div key={r.id} className="card">
            <div className="flex items-center justify-between gap-3">
              <p className="font-semibold text-gray-900">{r.customerName}</p>
              <div className="flex items-center gap-2">
                {r.status && (
                  <Badge variant={r.status === 'APPROVED' ? 'success' : r.status === 'PENDING' ? 'warning' : 'neutral'}>
                    {r.status}
                  </Badge>
                )}
                <span className="font-semibold text-brand-dark">★ {r.overallRating.toFixed(1)}</span>
              </div>
            </div>
            <p className="mt-1 text-sm text-gray-500">{r.barberName}</p>
            {r.comment && <p className="mt-2 text-gray-600">{r.comment}</p>}
            <div className="mt-3 flex flex-wrap gap-2">
              <PermissionGate permission="reviews.moderate">
                {r.status === 'PENDING' && (
                  <>
                    <button type="button" className="btn-primary !px-3 !py-1.5 text-xs" onClick={() => moderate(r, 'APPROVED')}>
                      Approve
                    </button>
                    <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => moderate(r, 'HIDDEN')}>
                      Hide
                    </button>
                  </>
                )}
              </PermissionGate>
              {!r.ownerResponse && (
                <PermissionGate permission="reviews.respond">
                  <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => respond(r)}>
                    Respond
                  </button>
                </PermissionGate>
              )}
            </div>
            {r.ownerResponse && (
              <p className="mt-3 rounded-xl bg-amber-50 p-3 text-sm text-brand-dark ring-1 ring-amber-200/60">
                Owner: {r.ownerResponse}
              </p>
            )}
          </div>
        ))}
      </div>
    </div>
  );
}
