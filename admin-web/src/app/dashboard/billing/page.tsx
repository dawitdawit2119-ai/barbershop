'use client';

import { CreditCard, ExternalLink } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { Badge } from '@/components/ui/Badge';
import { useErp } from '@/contexts/ErpContext';
import type { SaasInvoice, SaasPlan, SaasSubscription } from '@/lib/types';

export default function BillingPage() {
  const { context } = useErp();
  const [subscription, setSubscription] = useState<SaasSubscription | null>(null);
  const [plans, setPlans] = useState<SaasPlan[]>([]);
  const [invoices, setInvoices] = useState<SaasInvoice[]>([]);
  const [loading, setLoading] = useState(true);
  const [checkingOut, setCheckingOut] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const [sub, planList, invoiceList] = await Promise.all([
        api.saasSubscription(),
        api.saasPlans(),
        api.saasInvoices(),
      ]);
      setSubscription(sub);
      setPlans(planList);
      setInvoices(invoiceList);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  async function upgrade(planId: string) {
    setCheckingOut(planId);
    try {
      const checkout = await api.saasCheckout(planId, context?.currentUser.email);
      if (checkout.checkoutUrl) {
        window.open(checkout.checkoutUrl, '_blank', 'noopener,noreferrer');
      }
      await load();
    } finally {
      setCheckingOut(null);
    }
  }

  if (loading) return <LoadingGrid cards={2} variant="bento" />;
  if (!subscription) return <div className="card text-gray-500">No subscription data.</div>;

  const branchPct = subscription.maxBranches
    ? Math.min(100, Math.round((subscription.activeBranches / subscription.maxBranches) * 100))
    : 0;
  const barberPct = subscription.maxBarbers
    ? Math.min(100, Math.round((subscription.activeBarbers / subscription.maxBarbers) * 100))
    : 0;

  return (
    <div className="animate-fade-in space-y-8">
      <PageHeader
        icon={CreditCard}
        title="Subscription & Billing"
        subtitle="Manage your plan, usage limits, and payment history"
      />

      <div className="card max-w-3xl">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <p className="label-caps">Current plan</p>
            <h2 className="mt-1 font-display text-2xl font-black">{subscription.planName}</h2>
            <p className="mt-1 text-sm text-gray-500">
              {subscription.monthlyPriceEtb.toLocaleString()} ETB / month
            </p>
          </div>
          <Badge>{subscription.status}</Badge>
        </div>

        {subscription.trialEndsAt && subscription.status === 'TRIAL' && (
          <p className="mt-4 text-sm text-amber-700">
            Trial ends {new Date(subscription.trialEndsAt).toLocaleDateString()}
          </p>
        )}
        {subscription.graceEndsAt && subscription.status === 'GRACE' && (
          <p className="mt-4 text-sm text-red-600">
            Grace period ends {new Date(subscription.graceEndsAt).toLocaleDateString()} — renew to avoid suspension
          </p>
        )}

        <div className="mt-6 grid gap-4 sm:grid-cols-2">
          <UsageMeter label="Branches" used={subscription.activeBranches} max={subscription.maxBranches} pct={branchPct} />
          <UsageMeter label="Barbers" used={subscription.activeBarbers} max={subscription.maxBarbers} pct={barberPct} />
        </div>

        <div className="mt-6 flex flex-wrap gap-2 text-xs text-gray-600">
          {subscription.featurePos && <span className="rounded-full bg-gray-100 px-2 py-1">POS</span>}
          {subscription.featureInventory && <span className="rounded-full bg-gray-100 px-2 py-1">Inventory</span>}
          {subscription.featureAi && <span className="rounded-full bg-gray-100 px-2 py-1">AI</span>}
          {subscription.featureAnalytics && <span className="rounded-full bg-gray-100 px-2 py-1">Analytics</span>}
        </div>
      </div>

      <div>
        <h3 className="mb-4 font-display text-lg font-bold">Available plans</h3>
        <div className="grid gap-4 md:grid-cols-3">
          {plans.map((plan) => {
            const current = plan.name === subscription.planName;
            return (
              <div key={plan.id} className={`card ${current ? 'ring-2 ring-brand' : ''}`}>
                <p className="font-display text-lg font-black">{plan.name}</p>
                <p className="mt-1 text-2xl font-bold">{plan.monthlyPriceEtb.toLocaleString()} ETB</p>
                <p className="mt-2 text-sm text-gray-500">
                  {plan.maxBranches} branches · {plan.maxBarbers} barbers
                </p>
                <ul className="mt-3 space-y-1 text-xs text-gray-600">
                  {plan.featurePos && <li>POS checkout</li>}
                  {plan.featureInventory && <li>Inventory & procurement</li>}
                  {plan.featureAi && <li>AI assistants</li>}
                  {plan.featureAnalytics && <li>Financial analytics</li>}
                </ul>
                <button
                  type="button"
                  className="btn-primary mt-4 w-full"
                  disabled={current || checkingOut === plan.id}
                  onClick={() => upgrade(plan.id)}
                >
                  {checkingOut === plan.id ? 'Opening checkout…' : current ? 'Current plan' : 'Upgrade & pay'}
                  {!current && <ExternalLink size={14} className="ml-1 inline" />}
                </button>
              </div>
            );
          })}
        </div>
      </div>

      <div>
        <h3 className="mb-4 font-display text-lg font-bold">Billing history</h3>
        <div className="card overflow-x-auto">
          {invoices.length === 0 ? (
            <p className="text-sm text-gray-500">No invoices yet.</p>
          ) : (
            <table className="w-full text-left text-sm">
              <thead>
                <tr className="border-b text-gray-500">
                  <th className="py-2 pr-4">Date</th>
                  <th className="py-2 pr-4">Plan</th>
                  <th className="py-2 pr-4">Amount</th>
                  <th className="py-2">Status</th>
                </tr>
              </thead>
              <tbody>
                {invoices.map((inv) => (
                  <tr key={inv.id} className="border-b border-gray-100">
                    <td className="py-3 pr-4">{new Date(inv.createdAt).toLocaleDateString()}</td>
                    <td className="py-3 pr-4">{inv.plan?.name ?? '—'}</td>
                    <td className="py-3 pr-4">{inv.amountEtb.toLocaleString()} ETB</td>
                    <td className="py-3">
                      <Badge>{inv.status}</Badge>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </div>
    </div>
  );
}

function UsageMeter({
  label,
  used,
  max,
  pct,
}: {
  label: string;
  used: number;
  max: number;
  pct: number;
}) {
  return (
    <div>
      <div className="mb-1 flex justify-between text-sm">
        <span>{label}</span>
        <span className="text-gray-500">
          {used} / {max}
        </span>
      </div>
      <div className="h-2 overflow-hidden rounded-full bg-gray-100">
        <div
          className={`h-full rounded-full ${pct >= 100 ? 'bg-red-500' : pct >= 80 ? 'bg-amber-500' : 'bg-brand'}`}
          style={{ width: `${pct}%` }}
        />
      </div>
    </div>
  );
}
