'use client';

import { Megaphone, Users } from 'lucide-react';
import { useMemo, useState } from 'react';
import { useRouter } from 'next/navigation';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { Modal } from '@/components/ui/Modal';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { PermissionGate } from '@/components/PermissionGate';
import { useFetch } from '@/hooks/useFetch';
import type { CustomerProfile, SegmentSummary } from '@/lib/types';

const PIPELINE = ['CRM', 'Segment', 'Campaign', 'Audience', 'Notification', 'Delivery', 'Analytics'] as const;

export default function CrmPage() {
  const router = useRouter();
  const { data: customers, loading: customersLoading } = useFetch(() => api.crmCustomers(), []);
  const { data: segments, loading: segmentsLoading } = useFetch(() => api.crmSegments(), []);
  const [selected, setSelected] = useState<CustomerProfile | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [filterSegment, setFilterSegment] = useState<string | null>(null);
  const [campaignBusy, setCampaignBusy] = useState(false);
  const [campaignError, setCampaignError] = useState<string | null>(null);

  const filtered = useMemo(() => {
    const list = customers ?? [];
    if (!filterSegment) return list;
    return list.filter((c) => c.segment === filterSegment);
  }, [customers, filterSegment]);

  async function openCustomer(customer: CustomerProfile) {
    setDetailLoading(true);
    setSelected(customer);
    try {
      const detail = await api.crmCustomer(customer.id);
      setSelected(detail);
    } finally {
      setDetailLoading(false);
    }
  }

  async function createCampaignFromSegment(segment: SegmentSummary) {
    setCampaignBusy(true);
    setCampaignError(null);
    try {
      const daysThreshold = segment.segment === 'INACTIVE' ? 30 : 21;
      const rule = await api.createMarketingRule({
        name: `${segment.segment} rebooking`,
        trigger: 'CUSTOMER_INACTIVE',
        action: 'WHATSAPP',
        targetSegment: segment.segment,
        messageTemplate:
          segment.segment === 'INACTIVE'
            ? "Hi {name}! It's been a while — book your next cut before slots fill up."
            : `Hi {name}! We miss you — grab a slot this week.`,
        daysThreshold,
        active: true,
      });
      router.push(`/dashboard/marketing?ruleId=${rule.id}`);
    } catch (e) {
      setCampaignError(e instanceof Error ? e.message : 'Could not create campaign');
    } finally {
      setCampaignBusy(false);
    }
  }

  if (customersLoading || segmentsLoading) return <LoadingGrid cards={3} variant="bento" />;

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Users}
        title="Customer CRM"
        subtitle="Profiles and segments that feed marketing campaigns — not a campaign engine itself"
        badge={<Badge variant="brand">{(customers ?? []).length} customers</Badge>}
      />

      <div className="mb-6 rounded-2xl border border-gray-200 bg-gray-50 px-4 py-3 text-sm text-gray-700">
        <p className="font-medium text-gray-900">Connected pipeline</p>
        <ol className="mt-2 flex flex-wrap gap-2">
          {PIPELINE.map((step, i) => (
            <li
              key={step}
              className={`rounded-full px-3 py-1 text-xs font-semibold ${
                i <= 1 ? 'bg-brand text-white' : 'bg-white text-gray-500 ring-1 ring-gray-200'
              }`}
            >
              {step}
            </li>
          ))}
        </ol>
        <p className="mt-2 text-xs text-gray-500">
          Example: inactive &gt; 30 days → audience size → rebooking campaign → WhatsApp/SMS → bookings.
        </p>
      </div>

      {campaignError && (
        <div className="mb-4 rounded-2xl border border-rose-200 bg-rose-50 px-4 py-3 text-sm text-rose-700">
          {campaignError}
        </div>
      )}

      <section className="mb-8 grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
        {(segments ?? []).map((s) => (
          <div
            key={s.segment}
            className={`card cursor-pointer transition ${
              filterSegment === s.segment ? 'ring-2 ring-brand' : ''
            }`}
            onClick={() => setFilterSegment((prev) => (prev === s.segment ? null : s.segment))}
          >
            <p className="label-caps">{s.segment}</p>
            <p className="stat-value mt-2">{s.count.toLocaleString()}</p>
            <p className="mt-1 text-xs text-gray-500">{s.description}</p>
            <PermissionGate permission="marketing.manage">
              <button
                type="button"
                className="mt-3 text-sm font-semibold text-brand-dark hover:underline"
                disabled={campaignBusy || s.count === 0}
                onClick={(e) => {
                  e.stopPropagation();
                  createCampaignFromSegment(s);
                }}
              >
                <Megaphone size={14} className="mr-1 inline" />
                Create campaign
              </button>
            </PermissionGate>
          </div>
        ))}
      </section>

      {filterSegment && (
        <p className="mb-3 text-sm text-gray-600">
          Showing <strong>{filterSegment}</strong> · {filtered.length.toLocaleString()} customers{' '}
          <button type="button" className="underline" onClick={() => setFilterSegment(null)}>
            Clear
          </button>
        </p>
      )}

      <div className="overflow-x-auto rounded-2xl border border-gray-200 bg-white shadow-sm">
        <table className="min-w-full text-left text-sm">
          <thead className="border-b bg-gray-50 text-xs uppercase tracking-wide text-gray-500">
            <tr>
              <th className="px-4 py-3">Customer</th>
              <th className="px-4 py-3">Segment</th>
              <th className="px-4 py-3">Visits</th>
              <th className="px-4 py-3">LTV</th>
              <th className="px-4 py-3">Cancels</th>
              <th className="px-4 py-3">No-shows</th>
            </tr>
          </thead>
          <tbody>
            {filtered.map((c) => (
              <tr
                key={c.id}
                className="cursor-pointer border-b last:border-0 hover:bg-amber-50/50"
                onClick={() => openCustomer(c)}
              >
                <td className="px-4 py-3">
                  <p className="font-medium text-gray-900">{c.fullName}</p>
                  <p className="text-xs text-gray-500">{c.phone}</p>
                </td>
                <td className="px-4 py-3">
                  <Badge variant={c.segment === 'VIP' ? 'brand' : c.segment === 'AT_RISK' ? 'warning' : 'neutral'}>
                    {c.segment}
                  </Badge>
                </td>
                <td className="px-4 py-3">{c.totalVisits}</td>
                <td className="px-4 py-3">{c.lifetimeValueEtb.toLocaleString()} ETB</td>
                <td className="px-4 py-3">{c.cancellationCount}</td>
                <td className="px-4 py-3">{c.noShowCount}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <Modal open={selected != null} onClose={() => setSelected(null)} title={selected?.fullName ?? 'Customer'}>
        {detailLoading || !selected ? (
          <p className="text-sm text-gray-500">Loading profile…</p>
        ) : (
          <dl className="grid gap-3 text-sm sm:grid-cols-2">
            <div>
              <dt className="label-caps">Phone</dt>
              <dd className="mt-1 font-medium">{selected.phone}</dd>
            </div>
            <div>
              <dt className="label-caps">Segment</dt>
              <dd className="mt-1">{selected.segment}</dd>
            </div>
            <div>
              <dt className="label-caps">Visits</dt>
              <dd className="mt-1">{selected.totalVisits}</dd>
            </div>
            <div>
              <dt className="label-caps">Lifetime value</dt>
              <dd className="mt-1">{selected.lifetimeValueEtb.toLocaleString()} ETB</dd>
            </div>
            <div>
              <dt className="label-caps">Favorite barber</dt>
              <dd className="mt-1">{selected.favoriteBarberName ?? '—'}</dd>
            </div>
            <div>
              <dt className="label-caps">Favorite service</dt>
              <dd className="mt-1">{selected.favoriteServiceName ?? '—'}</dd>
            </div>
          </dl>
        )}
      </Modal>
    </div>
  );
}
