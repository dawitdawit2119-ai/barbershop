'use client';

import { useState } from 'react';
import { Check, ShieldCheck, X } from 'lucide-react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import { useFetch } from '@/hooks/useFetch';
import type { ManualPayment } from '@/lib/types';

export default function PaymentsPage() {
  const { context } = useErp();
  const { data, loading, reload } = useFetch(() => api.pendingPayments(), []);
  const payments = data ?? [];
  const [acting, setActing] = useState<string | null>(null);

  async function verify(id: string, approve: boolean) {
    if (!context?.currentUser.id) return;
    setActing(id);
    try {
      await api.verifyPayment(id, context.currentUser.id, approve);
      reload();
    } finally {
      setActing(null);
    }
  }

  if (loading) return <LoadingGrid cards={2} variant="bento" />;

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={ShieldCheck}
        title="Payment Verification"
        subtitle="Review manual Telebirr and bank transfer submissions"
        badge={
          payments.length > 0 ? (
            <Badge variant="warning">{payments.length} pending</Badge>
          ) : (
            <Badge variant="success">All clear</Badge>
          )
        }
      />

      {payments.length === 0 ? (
        <EmptyState
          icon={ShieldCheck}
          title="No pending payments"
          description="When customers submit manual payment proof, they'll appear here."
        />
      ) : (
        <div className="grid gap-5 lg:grid-cols-2">
          {payments.map((p: ManualPayment) => (
            <div key={p.id} className="ticket-card animate-slide-up">
              <div className="ticket-top">
                <div className="flex items-center justify-between">
                  <span className="rounded-md border border-amber-300 bg-amber-50 px-2 py-0.5 text-[10px] font-bold tracking-widest text-brand-dark">
                    {p.paymentMethod}
                  </span>
                  <Badge variant="warning">{p.status}</Badge>
                </div>
                <p className="mt-4 font-display text-2xl font-extrabold text-gray-900">
                  {p.amountEtb.toLocaleString()} ETB
                </p>
                <p className="mt-1 text-sm text-gray-600">{p.customerName}</p>
                <p className="font-mono text-xs text-brand-dark">{p.transactionReference}</p>
              </div>
              <PermissionGate permission="payments.verify">
                <div className="ticket-actions">
                  <button
                    type="button"
                    disabled={acting === p.id}
                    onClick={() => verify(p.id, true)}
                    className="btn-success flex-1"
                  >
                    <Check size={16} />
                    Approve
                  </button>
                  <button
                    type="button"
                    disabled={acting === p.id}
                    onClick={() => verify(p.id, false)}
                    className="btn-danger flex-1"
                  >
                    <X size={16} />
                    Reject
                  </button>
                </div>
              </PermissionGate>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
