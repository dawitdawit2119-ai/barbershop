'use client';

import Link from 'next/link';
import { useParams, useRouter } from 'next/navigation';
import { ArrowLeft, Building2 } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { enterSupportSession } from '@/lib/auth';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import type { PlatformStaffUser, PlatformTenantDetail, SaasPlan } from '@/lib/types';

const STATUSES = ['TRIAL', 'ACTIVE', 'GRACE', 'SUSPENDED', 'CANCELLED'];

function parseErrorMessage(err: unknown): string {
  if (!(err instanceof Error)) return 'Something went wrong';
  try {
    const parsed = JSON.parse(err.message) as { message?: string };
    return parsed.message ?? err.message;
  } catch {
    return err.message || 'Something went wrong';
  }
}

function formatDate(value?: string) {
  if (!value) return '—';
  return new Date(value).toLocaleString();
}

export default function PlatformTenantDetailPage() {
  const params = useParams();
  const router = useRouter();
  const organizationId = params.id as string;

  const [detail, setDetail] = useState<PlatformTenantDetail | null>(null);
  const [plans, setPlans] = useState<SaasPlan[]>([]);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [draft, setDraft] = useState({ planId: '', status: '', extendTrialDays: 7 });
  const [users, setUsers] = useState<PlatformStaffUser[]>([]);
  const [supportMsg, setSupportMsg] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [tenantDetail, planList, tenantUsers] = await Promise.all([
        api.platformTenant(organizationId),
        api.saasPlans(),
        api.platformTenantUsers(organizationId).catch(() => []),
      ]);
      setDetail(tenantDetail);
      setPlans(planList);
      setUsers(tenantUsers);
      setDraft({
        planId: tenantDetail.summary.planId ?? planList[0]?.id ?? '',
        status: tenantDetail.summary.status,
        extendTrialDays: 7,
      });
    } catch (err) {
      setError(parseErrorMessage(err));
    } finally {
      setLoading(false);
    }
  }, [organizationId]);

  useEffect(() => {
    load();
  }, [load]);

  async function saveSubscription() {
    setSaving(true);
    setError(null);
    try {
      const updated = await api.updatePlatformTenantSubscription(organizationId, {
        planId: draft.planId || undefined,
        status: draft.status || undefined,
        extendTrialDays: draft.extendTrialDays > 0 ? draft.extendTrialDays : undefined,
      });
      setDetail(updated);
    } catch (err) {
      setError(parseErrorMessage(err));
    } finally {
      setSaving(false);
    }
  }

  if (loading) {
    return <p className="text-sm text-gray-500">Loading tenant…</p>;
  }

  if (!detail) {
    return (
      <div>
        <Link href="/platform/tenants" className="mb-4 inline-flex items-center gap-1 text-sm text-gray-600 hover:underline">
          <ArrowLeft size={16} />
          Back to tenants
        </Link>
        <p className="text-sm text-red-600">{error ?? 'Tenant not found'}</p>
      </div>
    );
  }

  const { summary } = detail;

  return (
    <div className="animate-fade-in space-y-6">
      <Link href="/platform/tenants" className="inline-flex items-center gap-1 text-sm text-gray-600 hover:underline">
        <ArrowLeft size={16} />
        Back to tenants
      </Link>

      <PageHeader
        icon={Building2}
        title={summary.organizationName}
        subtitle={`Owner: ${summary.ownerEmail ?? '—'} · ${summary.organizationId}`}
      />

      {error && (
        <div className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700">{error}</div>
      )}

      <div className="grid gap-6 lg:grid-cols-2">
        <div className="card space-y-3">
          <h2 className="font-display text-lg font-bold">Subscription</h2>
          <div className="grid grid-cols-2 gap-3 text-sm">
            <div>
              <p className="text-gray-500">Plan</p>
              <p className="font-medium">{summary.planName}</p>
            </div>
            <div>
              <p className="text-gray-500">Status</p>
              <Badge>{summary.status}</Badge>
            </div>
            <div>
              <p className="text-gray-500">Trial ends</p>
              <p>{formatDate(summary.trialEndsAt)}</p>
            </div>
            <div>
              <p className="text-gray-500">Period end</p>
              <p>{formatDate(summary.currentPeriodEnd)}</p>
            </div>
            <div>
              <p className="text-gray-500">Branches</p>
              <p>
                {summary.activeBranches}/{summary.maxBranches}
              </p>
            </div>
            <div>
              <p className="text-gray-500">Barbers</p>
              <p>
                {summary.activeBarbers}/{summary.maxBarbers}
              </p>
            </div>
          </div>
        </div>

        <div className="card space-y-4">
          <h2 className="font-display text-lg font-bold">Manage subscription</h2>
          <label className="block">
            <span className="label-caps">Plan</span>
            <select
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2 text-sm"
              value={draft.planId}
              onChange={(e) => setDraft((d) => ({ ...d, planId: e.target.value }))}
            >
              {plans.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name}
                </option>
              ))}
            </select>
          </label>
          <label className="block">
            <span className="label-caps">Status</span>
            <select
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2 text-sm"
              value={draft.status}
              onChange={(e) => setDraft((d) => ({ ...d, status: e.target.value }))}
            >
              {STATUSES.map((s) => (
                <option key={s} value={s}>
                  {s}
                </option>
              ))}
            </select>
          </label>
          <label className="block">
            <span className="label-caps">Extend trial (days)</span>
            <input
              type="number"
              min={0}
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2 text-sm"
              value={draft.extendTrialDays}
              onChange={(e) => setDraft((d) => ({ ...d, extendTrialDays: Number(e.target.value) }))}
            />
          </label>
          <button type="button" className="btn-primary" disabled={saving} onClick={saveSubscription}>
            {saving ? 'Saving…' : 'Save changes'}
          </button>
        </div>
      </div>

      <div className="card overflow-x-auto">
        <h2 className="mb-4 font-display text-lg font-bold">Staff ({detail.staffCount})</h2>
        {detail.staff.length === 0 ? (
          <p className="text-sm text-gray-500">No staff accounts.</p>
        ) : (
          <table className="w-full min-w-[480px] text-left text-sm">
            <thead>
              <tr className="border-b text-gray-500">
                <th className="py-2 pr-4">Email</th>
                <th className="py-2 pr-4">Role</th>
                <th className="py-2">Active</th>
              </tr>
            </thead>
            <tbody>
              {detail.staff.map((member) => (
                <tr key={member.id} className="border-b border-gray-100">
                  <td className="py-2 pr-4">{member.email}</td>
                  <td className="py-2 pr-4">{member.role}</td>
                  <td className="py-2">{member.active ? 'Yes' : 'No'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      <div className="card overflow-x-auto">
        <h2 className="mb-4 font-display text-lg font-bold">Billing invoices</h2>
        {detail.invoices.length === 0 ? (
          <p className="text-sm text-gray-500">No invoices yet.</p>
        ) : (
          <table className="w-full min-w-[560px] text-left text-sm">
            <thead>
              <tr className="border-b text-gray-500">
                <th className="py-2 pr-4">Date</th>
                <th className="py-2 pr-4">Plan</th>
                <th className="py-2 pr-4">Amount</th>
                <th className="py-2">Status</th>
              </tr>
            </thead>
            <tbody>
              {detail.invoices.map((invoice) => (
                <tr key={invoice.id} className="border-b border-gray-100">
                  <td className="py-2 pr-4">{formatDate(invoice.createdAt)}</td>
                  <td className="py-2 pr-4">{invoice.planName ?? invoice.plan?.name ?? '—'}</td>
                  <td className="py-2 pr-4">{Number(invoice.amountEtb).toLocaleString()} ETB</td>
                  <td className="py-2">
                    <Badge>{invoice.status}</Badge>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      <div className="card overflow-x-auto">
        <h2 className="mb-4 font-display text-lg font-bold">Support / impersonation</h2>
        {supportMsg && <p className="mb-3 text-sm text-emerald-700">{supportMsg}</p>}
        {users.length === 0 ? (
          <p className="text-sm text-gray-500">No staff accounts found.</p>
        ) : (
          <table className="w-full min-w-[480px] text-left text-sm">
            <thead>
              <tr className="border-b text-gray-500">
                <th className="py-2 pr-4">Email</th>
                <th className="py-2 pr-4">Role</th>
                <th className="py-2">Support</th>
              </tr>
            </thead>
            <tbody>
              {users.map((u) => (
                <tr key={u.id} className="border-b border-gray-100">
                  <td className="py-2 pr-4">{u.email}</td>
                  <td className="py-2 pr-4">{u.role}</td>
                  <td className="py-2">
                    <button
                      type="button"
                      className="text-sm font-semibold text-brand-dark hover:underline"
                      onClick={async () => {
                        try {
                          const session = await api.impersonateTenantUser(organizationId, { targetUserId: u.id });
                          enterSupportSession(session);
                          setSupportMsg(`Entered tenant as ${session.targetEmail}.`);
                          router.push('/dashboard');
                        } catch (err) {
                          setError(parseErrorMessage(err));
                        }
                      }}
                    >
                      Enter as this user
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      <div className="card overflow-x-auto">
        <h2 className="mb-4 font-display text-lg font-bold">Platform audit trail</h2>
        {detail.recentAudit.length === 0 ? (
          <p className="text-sm text-gray-500">No platform actions recorded for this tenant.</p>
        ) : (
          <table className="w-full min-w-[640px] text-left text-sm">
            <thead>
              <tr className="border-b text-gray-500">
                <th className="py-2 pr-4">When</th>
                <th className="py-2 pr-4">Action</th>
                <th className="py-2 pr-4">By</th>
                <th className="py-2">Change</th>
              </tr>
            </thead>
            <tbody>
              {detail.recentAudit.map((entry) => (
                <tr key={entry.id} className="border-b border-gray-100 align-top">
                  <td className="py-2 pr-4 whitespace-nowrap">{formatDate(entry.createdAt)}</td>
                  <td className="py-2 pr-4">{entry.action}</td>
                  <td className="py-2 pr-4">{entry.userEmail}</td>
                  <td className="py-2 text-xs text-gray-600">
                    {entry.oldValues && <p className="line-through opacity-70">{entry.oldValues}</p>}
                    {entry.newValues && <p>{entry.newValues}</p>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  );
}
