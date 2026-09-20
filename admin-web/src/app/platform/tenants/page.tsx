'use client';

import Link from 'next/link';
import { Building2, Plus, RefreshCw } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { Modal } from '@/components/ui/Modal';
import type { PlatformTenant, SaasPlan } from '@/lib/types';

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

export default function PlatformTenantsPage() {
  const [tenants, setTenants] = useState<PlatformTenant[]>([]);
  const [plans, setPlans] = useState<SaasPlan[]>([]);
  const [loading, setLoading] = useState(true);
  const [selected, setSelected] = useState<PlatformTenant | null>(null);
  const [draft, setDraft] = useState({ planId: '', status: '', extendTrialDays: 7 });
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [createOpen, setCreateOpen] = useState(false);
  const [creating, setCreating] = useState(false);
  const [createForm, setCreateForm] = useState({
    organizationName: '',
    branchName: '',
    area: 'Bole',
    ownerEmail: '',
    ownerPassword: '',
    planId: '',
  });

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [tenantList, planList] = await Promise.all([api.platformTenants(), api.saasPlans()]);
      setTenants(tenantList);
      setPlans(planList);
    } catch (err) {
      setError(parseErrorMessage(err));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  function openManage(tenant: PlatformTenant) {
    setSelected(tenant);
    setError(null);
    setDraft({
      planId: tenant.planId ?? plans[0]?.id ?? '',
      status: tenant.status,
      extendTrialDays: 7,
    });
  }

  async function save() {
    if (!selected) return;
    setSaving(true);
    setError(null);
    try {
      await api.updatePlatformTenantSubscription(selected.organizationId, {
        planId: draft.planId || undefined,
        status: draft.status || undefined,
        extendTrialDays: draft.extendTrialDays > 0 ? draft.extendTrialDays : undefined,
      });
      setSelected(null);
      await load();
    } catch (err) {
      setError(parseErrorMessage(err));
    } finally {
      setSaving(false);
    }
  }

  async function createTenant() {
    setCreating(true);
    setError(null);
    try {
      const detail = await api.createPlatformTenant({
        organizationName: createForm.organizationName.trim(),
        branchName: createForm.branchName.trim(),
        area: createForm.area.trim(),
        ownerEmail: createForm.ownerEmail.trim(),
        ownerPassword: createForm.ownerPassword,
        planId: createForm.planId || undefined,
      });
      setCreateOpen(false);
      setCreateForm({
        organizationName: '',
        branchName: '',
        area: 'Bole',
        ownerEmail: '',
        ownerPassword: '',
        planId: '',
      });
      await load();
      window.location.href = `/platform/tenants/${detail.summary.organizationId}`;
    } catch (err) {
      setError(parseErrorMessage(err));
    } finally {
      setCreating(false);
    }
  }

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Building2}
        title="Tenant Management"
        subtitle="All organizations on the Barbershop OS platform"
        action={
          <div className="flex gap-2">
            <button type="button" className="btn-primary" onClick={() => { setCreateOpen(true); setError(null); }}>
              <Plus size={16} />
              Create tenant
            </button>
            <button type="button" className="btn-secondary" onClick={load} disabled={loading}>
              <RefreshCw size={16} />
              Refresh
            </button>
          </div>
        }
      />

      {error && !selected && !createOpen && (
        <div className="mb-4 rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700">{error}</div>
      )}

      <div className="card overflow-x-auto">
        {loading ? (
          <p className="text-sm text-gray-500">Loading tenants…</p>
        ) : tenants.length === 0 ? (
          <p className="text-sm text-gray-500">No organizations registered yet.</p>
        ) : (
          <table className="w-full min-w-[720px] text-left text-sm">
            <thead>
              <tr className="border-b text-gray-500">
                <th className="py-3 pr-4">Organization</th>
                <th className="py-3 pr-4">Owner</th>
                <th className="py-3 pr-4">Plan</th>
                <th className="py-3 pr-4">Status</th>
                <th className="py-3 pr-4">Usage</th>
                <th className="py-3">Actions</th>
              </tr>
            </thead>
            <tbody>
              {tenants.map((tenant) => (
                <tr key={tenant.organizationId} className="border-b border-gray-100">
                  <td className="py-3 pr-4">
                    <Link
                      href={`/platform/tenants/${tenant.organizationId}`}
                      className="font-semibold text-gray-900 hover:underline"
                    >
                      {tenant.organizationName}
                    </Link>
                    <p className="text-xs text-gray-400">{tenant.organizationId.slice(0, 8)}…</p>
                  </td>
                  <td className="py-3 pr-4 text-gray-600">{tenant.ownerEmail ?? '—'}</td>
                  <td className="py-3 pr-4">{tenant.planName}</td>
                  <td className="py-3 pr-4">
                    <Badge>{tenant.status}</Badge>
                  </td>
                  <td className="py-3 pr-4 text-gray-600">
                    {tenant.activeBranches}/{tenant.maxBranches} branches · {tenant.activeBarbers}/{tenant.maxBarbers}{' '}
                    barbers
                  </td>
                  <td className="py-3">
                    <button type="button" className="text-sm font-semibold text-brand-dark hover:underline" onClick={() => openManage(tenant)}>
                      Manage
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      <Modal open={selected != null} onClose={() => setSelected(null)} title={`Manage ${selected?.organizationName ?? 'tenant'}`}>
        {selected && (
          <div className="space-y-4">
            {error && (
              <div className="rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{error}</div>
            )}

            <label className="block">
              <span className="label-caps">Plan</span>
              <select
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={draft.planId}
                onChange={(e) => setDraft((d) => ({ ...d, planId: e.target.value }))}
              >
                {plans.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.name} — {p.monthlyPriceEtb.toLocaleString()} ETB/mo
                  </option>
                ))}
              </select>
            </label>

            <label className="block">
              <span className="label-caps">Subscription status</span>
              <select
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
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
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={draft.extendTrialDays}
                onChange={(e) => setDraft((d) => ({ ...d, extendTrialDays: Number(e.target.value) }))}
              />
            </label>

            <div className="flex justify-end gap-2 pt-2">
              <button type="button" className="btn-secondary" onClick={() => setSelected(null)}>
                Cancel
              </button>
              <button type="button" className="btn-primary" disabled={saving} onClick={save}>
                {saving ? 'Saving…' : 'Save changes'}
              </button>
            </div>
          </div>
        )}
      </Modal>

      <Modal open={createOpen} onClose={() => setCreateOpen(false)} title="Create tenant">
        <div className="space-y-4">
          {error && (
            <div className="rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{error}</div>
          )}

          <label className="block">
            <span className="label-caps">Organization name</span>
            <input
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
              value={createForm.organizationName}
              onChange={(e) => setCreateForm((f) => ({ ...f, organizationName: e.target.value }))}
            />
          </label>

          <label className="block">
            <span className="label-caps">Branch name</span>
            <input
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
              value={createForm.branchName}
              onChange={(e) => setCreateForm((f) => ({ ...f, branchName: e.target.value }))}
            />
          </label>

          <label className="block">
            <span className="label-caps">Area</span>
            <input
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
              value={createForm.area}
              onChange={(e) => setCreateForm((f) => ({ ...f, area: e.target.value }))}
            />
          </label>

          <label className="block">
            <span className="label-caps">Owner email</span>
            <input
              type="email"
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
              value={createForm.ownerEmail}
              onChange={(e) => setCreateForm((f) => ({ ...f, ownerEmail: e.target.value }))}
            />
          </label>

          <label className="block">
            <span className="label-caps">Owner password</span>
            <input
              type="password"
              minLength={8}
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
              value={createForm.ownerPassword}
              onChange={(e) => setCreateForm((f) => ({ ...f, ownerPassword: e.target.value }))}
            />
          </label>

          <label className="block">
            <span className="label-caps">Plan (optional)</span>
            <select
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
              value={createForm.planId}
              onChange={(e) => setCreateForm((f) => ({ ...f, planId: e.target.value }))}
            >
              <option value="">Trial (STARTER)</option>
              {plans.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name}
                </option>
              ))}
            </select>
          </label>

          <div className="flex justify-end gap-2 pt-2">
            <button type="button" className="btn-secondary" onClick={() => setCreateOpen(false)}>
              Cancel
            </button>
            <button
              type="button"
              className="btn-primary"
              disabled={creating || !createForm.organizationName || !createForm.branchName || !createForm.ownerEmail || createForm.ownerPassword.length < 8}
              onClick={createTenant}
            >
              {creating ? 'Creating…' : 'Create tenant'}
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
}
