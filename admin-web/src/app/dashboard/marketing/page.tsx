'use client';

import { Suspense, useEffect, useMemo, useState } from 'react';
import { Megaphone, Plus, Send, Trash2 } from 'lucide-react';
import { useSearchParams } from 'next/navigation';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { Modal } from '@/components/ui/Modal';
import { PermissionGate } from '@/components/PermissionGate';
import { useFetch } from '@/hooks/useFetch';
import type { CampaignAudiencePreview, CampaignStats, ErpBranch, MarketingRule } from '@/lib/types';

const FALLBACK_TRIGGERS = [
  'CUSTOMER_INACTIVE',
  'BIRTHDAY',
  'APPOINTMENT_COMPLETED',
  'MEMBERSHIP_EXPIRING',
  'LOYALTY_MILESTONE',
  'NEW_CUSTOMER',
  'ABANDONED_BOOKING',
];
const FALLBACK_ACTIONS = ['PUSH', 'SMS', 'WHATSAPP', 'EMAIL', 'LOYALTY_REWARD'];
const FALLBACK_SEGMENTS = ['INACTIVE', 'AT_RISK', 'VIP', 'REGULAR', 'NEW', 'ALL'];

const BATCH_TRIGGERS = new Set(['CUSTOMER_INACTIVE']);

const TRIGGER_LABELS: Record<string, string> = {
  CUSTOMER_INACTIVE: 'Customer inactive',
  BIRTHDAY: 'Birthday',
  APPOINTMENT_COMPLETED: 'Appointment completed',
  MEMBERSHIP_EXPIRING: 'Membership expiring',
  LOYALTY_MILESTONE: 'Loyalty milestone',
  NEW_CUSTOMER: 'New customer',
  ABANDONED_BOOKING: 'Abandoned booking',
};

const ACTION_LABELS: Record<string, string> = {
  PUSH: 'Push',
  SMS: 'SMS',
  WHATSAPP: 'WhatsApp',
  EMAIL: 'Email',
  LOYALTY_REWARD: 'Loyalty reward',
};

type RuleForm = {
  name: string;
  trigger: string;
  action: string;
  targetSegment: string;
  messageTemplate: string;
  daysThreshold: number;
  branchId: string;
  serviceId: string;
  minSpendEtb: string;
  minVisitCount: string;
  loyaltyMilestoneVisits: string;
  loyaltyPointsReward: string;
  active: boolean;
};

const emptyForm = (): RuleForm => ({
  name: '',
  trigger: 'CUSTOMER_INACTIVE',
  action: 'WHATSAPP',
  targetSegment: 'ALL',
  messageTemplate: "Hi {name}! It's been a while — book your next cut before slots fill up.",
  daysThreshold: 30,
  branchId: '',
  serviceId: '',
  minSpendEtb: '',
  minVisitCount: '',
  loyaltyMilestoneVisits: '',
  loyaltyPointsReward: '',
  active: true,
});

function triggerOf(rule: MarketingRule): string {
  return rule.trigger || rule.ruleType || 'CUSTOMER_INACTIVE';
}

function actionOf(rule: MarketingRule): string {
  return rule.action || rule.channel || 'SMS';
}

function toPayload(form: RuleForm) {
  return {
    name: form.name,
    trigger: form.trigger,
    action: form.action,
    targetSegment: form.targetSegment,
    messageTemplate: form.messageTemplate,
    daysThreshold: form.daysThreshold,
    branchId: form.branchId || null,
    serviceId: form.serviceId || null,
    minSpendEtb: form.minSpendEtb === '' ? null : Number(form.minSpendEtb),
    minVisitCount: form.minVisitCount === '' ? null : Number(form.minVisitCount),
    loyaltyMilestoneVisits:
      form.loyaltyMilestoneVisits === '' ? null : Number(form.loyaltyMilestoneVisits),
    loyaltyPointsReward:
      form.loyaltyPointsReward === '' ? null : Number(form.loyaltyPointsReward),
    active: form.active,
  };
}

export default function MarketingPage() {
  return (
    <Suspense fallback={<LoadingGrid cards={2} variant="bento" />}>
      <MarketingPageInner />
    </Suspense>
  );
}

function MarketingPageInner() {
  const searchParams = useSearchParams();
  const focusRuleId = searchParams.get('ruleId');

  const { data, loading, reload } = useFetch(() => api.marketingRules(), []);
  const { data: catalog } = useFetch(() => api.marketingCatalog(), []);
  const { data: branches } = useFetch(() => api.erpBranches(), []);

  const [open, setOpen] = useState(false);
  const [editing, setEditing] = useState<MarketingRule | null>(null);
  const [form, setForm] = useState<RuleForm>(emptyForm);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [audience, setAudience] = useState<CampaignAudiencePreview | null>(null);
  const [stats, setStats] = useState<CampaignStats | null>(null);
  const [busy, setBusy] = useState(false);
  const [dispatchNote, setDispatchNote] = useState<string | null>(null);
  const [services, setServices] = useState<Array<{ id: string; name: string }>>([]);

  const triggers = catalog?.triggers?.length ? catalog.triggers : FALLBACK_TRIGGERS;
  const actions = catalog?.actions?.length ? catalog.actions : FALLBACK_ACTIONS;
  const segments = catalog?.segments?.length ? catalog.segments : FALLBACK_SEGMENTS;

  const rules = data ?? [];
  const selected = useMemo(
    () => rules.find((r) => r.id === selectedId) ?? null,
    [rules, selectedId],
  );
  const selectedTrigger = selected ? triggerOf(selected) : null;
  const canSendNow = selectedTrigger != null && BATCH_TRIGGERS.has(selectedTrigger);

  useEffect(() => {
    if (focusRuleId) setSelectedId(focusRuleId);
    else if (rules.length && !selectedId) setSelectedId(rules[0].id);
  }, [focusRuleId, rules, selectedId]);

  useEffect(() => {
    if (!selectedId) {
      setAudience(null);
      setStats(null);
      return;
    }
    let cancelled = false;
    (async () => {
      try {
        const [aud, st] = await Promise.all([
          api.campaignAudience(selectedId),
          api.campaignStats(selectedId),
        ]);
        if (!cancelled) {
          setAudience(aud);
          setStats(st);
        }
      } catch {
        if (!cancelled) {
          setAudience(null);
          setStats(null);
        }
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [selectedId]);

  useEffect(() => {
    if (!form.branchId) {
      setServices([]);
      return;
    }
    let cancelled = false;
    (async () => {
      try {
        const list = await api.adminServices(form.branchId);
        if (!cancelled) {
          setServices(list.map((s) => ({ id: s.id, name: s.name })));
        }
      } catch {
        if (!cancelled) setServices([]);
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [form.branchId]);

  function openCreate() {
    setEditing(null);
    setForm(emptyForm());
    setError(null);
    setOpen(true);
  }

  function openEdit(rule: MarketingRule) {
    setEditing(rule);
    setForm({
      name: rule.name,
      trigger: triggerOf(rule),
      action: actionOf(rule),
      targetSegment: rule.targetSegment || 'ALL',
      messageTemplate: rule.messageTemplate,
      daysThreshold: rule.daysThreshold,
      branchId: rule.branchId ?? '',
      serviceId: rule.serviceId ?? '',
      minSpendEtb: rule.minSpendEtb != null ? String(rule.minSpendEtb) : '',
      minVisitCount: rule.minVisitCount != null ? String(rule.minVisitCount) : '',
      loyaltyMilestoneVisits:
        rule.loyaltyMilestoneVisits != null ? String(rule.loyaltyMilestoneVisits) : '',
      loyaltyPointsReward:
        rule.loyaltyPointsReward != null ? String(rule.loyaltyPointsReward) : '',
      active: rule.active,
    });
    setError(null);
    setOpen(true);
  }

  async function save() {
    setSaving(true);
    setError(null);
    try {
      const body = toPayload(form);
      const saved = editing
        ? await api.updateMarketingRule(editing.id, body)
        : await api.createMarketingRule(body);
      setOpen(false);
      await reload();
      setSelectedId(saved.id);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to save');
    } finally {
      setSaving(false);
    }
  }

  async function remove(rule: MarketingRule) {
    if (!confirm(`Delete rule “${rule.name}”?`)) return;
    await api.deleteMarketingRule(rule.id);
    if (selectedId === rule.id) setSelectedId(null);
    reload();
  }

  async function runCampaign() {
    if (!selected) return;
    setBusy(true);
    setDispatchNote(null);
    setError(null);
    try {
      const result = await api.dispatchCampaign(selected.id);
      setDispatchNote(
        `Sent ${result.sent.toLocaleString()} · failed ${result.failed} · skipped upcoming ${result.skippedUpcoming} · no phone ${result.skippedNoPhone}`,
      );
      const [aud, st] = await Promise.all([
        api.campaignAudience(selected.id),
        api.campaignStats(selected.id),
      ]);
      setAudience(aud);
      setStats(st);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Dispatch failed');
    } finally {
      setBusy(false);
    }
  }

  if (loading) return <LoadingGrid cards={2} variant="bento" />;

  const branchList = (branches ?? []) as ErpBranch[];
  const needsDays =
    form.trigger === 'CUSTOMER_INACTIVE' || form.trigger === 'MEMBERSHIP_EXPIRING';
  const needsMilestone = form.trigger === 'LOYALTY_MILESTONE';
  const needsRewardPoints = form.action === 'LOYALTY_REWARD';

  return (
    <div className="animate-fade-in space-y-8">
      <PageHeader
        icon={Megaphone}
        title="Marketing automation"
        subtitle="Trigger → conditions → action. Not a campaign platform."
        action={
          <PermissionGate permission="marketing.manage">
            <button type="button" className="btn-primary" onClick={() => openCreate()}>
              <Plus size={16} />
              New rule
            </button>
          </PermissionGate>
        }
      />

      {error && (
        <div className="rounded-2xl border border-rose-200 bg-rose-50 px-4 py-3 text-sm text-rose-700">
          {error}
        </div>
      )}
      {dispatchNote && (
        <div className="rounded-2xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800">
          {dispatchNote}
        </div>
      )}

      <div className="grid gap-6 lg:grid-cols-[300px_1fr]">
        <div className="space-y-2">
          <h2 className="font-display text-lg font-bold">Rules</h2>
          {rules.length === 0 ? (
            <p className="text-sm text-gray-500">No rules yet. Add a trigger and an action.</p>
          ) : (
            <ul className="space-y-2">
              {rules.map((rule) => (
                <li key={rule.id}>
                  <button
                    type="button"
                    onClick={() => setSelectedId(rule.id)}
                    className={`w-full rounded-2xl border px-4 py-3 text-left transition ${
                      selectedId === rule.id
                        ? 'border-brand bg-amber-50'
                        : 'border-gray-200 bg-white hover:border-gray-300'
                    }`}
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-sm font-semibold text-gray-900">{rule.name}</span>
                      <Badge variant={rule.active ? 'success' : 'neutral'}>
                        {rule.active ? 'Active' : 'Off'}
                      </Badge>
                    </div>
                    <p className="mt-1 text-xs text-gray-500">
                      {TRIGGER_LABELS[triggerOf(rule)] ?? triggerOf(rule)}
                      {' → '}
                      {ACTION_LABELS[actionOf(rule)] ?? actionOf(rule)}
                    </p>
                  </button>
                </li>
              ))}
            </ul>
          )}
        </div>

        <div className="space-y-6">
          {!selected ? (
            <div className="card text-sm text-gray-500">Select a rule to review conditions and delivery.</div>
          ) : (
            <>
              <div className="card space-y-4">
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div>
                    <h2 className="font-display text-xl font-bold">{selected.name}</h2>
                    <p className="mt-1 text-sm text-gray-500">
                      {TRIGGER_LABELS[triggerOf(selected)] ?? triggerOf(selected)}
                      {' → '}
                      {ACTION_LABELS[actionOf(selected)] ?? actionOf(selected)}
                      {selected.targetSegment && selected.targetSegment !== 'ALL'
                        ? ` · segment ${selected.targetSegment}`
                        : ''}
                      {selected.targetSegment === 'INACTIVE' ||
                      triggerOf(selected) === 'CUSTOMER_INACTIVE'
                        ? ` · ${selected.daysThreshold}d`
                        : ''}
                    </p>
                  </div>
                  <div className="flex flex-wrap gap-2">
                    <PermissionGate permission="marketing.manage">
                      <button type="button" className="btn-secondary" onClick={() => openEdit(selected)}>
                        Edit
                      </button>
                      {canSendNow && (
                        <button
                          type="button"
                          className="btn-primary"
                          disabled={busy || !selected.active}
                          onClick={runCampaign}
                        >
                          <Send size={16} />
                          Send now
                        </button>
                      )}
                      <button
                        type="button"
                        className="text-sm text-red-600 hover:underline"
                        onClick={() => remove(selected)}
                      >
                        <Trash2 size={14} className="inline" /> Delete
                      </button>
                    </PermissionGate>
                  </div>
                </div>

                <dl className="grid gap-3 text-sm sm:grid-cols-2">
                  {selected.branchId && (
                    <div>
                      <dt className="label-caps">Branch</dt>
                      <dd className="mt-1 text-gray-800">
                        {branchList.find((b) => b.id === selected.branchId)?.name ?? selected.branchId}
                      </dd>
                    </div>
                  )}
                  {selected.minVisitCount != null && (
                    <div>
                      <dt className="label-caps">Min visits</dt>
                      <dd className="mt-1 text-gray-800">{selected.minVisitCount}</dd>
                    </div>
                  )}
                  {selected.minSpendEtb != null && (
                    <div>
                      <dt className="label-caps">Min spend</dt>
                      <dd className="mt-1 text-gray-800">{selected.minSpendEtb} ETB</dd>
                    </div>
                  )}
                  {selected.loyaltyMilestoneVisits != null && (
                    <div>
                      <dt className="label-caps">Milestone visits</dt>
                      <dd className="mt-1 text-gray-800">{selected.loyaltyMilestoneVisits}</dd>
                    </div>
                  )}
                  {selected.loyaltyPointsReward != null && (
                    <div>
                      <dt className="label-caps">Reward points</dt>
                      <dd className="mt-1 text-gray-800">{selected.loyaltyPointsReward}</dd>
                    </div>
                  )}
                </dl>

                {canSendNow && (
                  <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
                    <div>
                      <p className="label-caps">Audience</p>
                      <p className="stat-value mt-1">
                        {(audience?.audienceSize ?? stats?.audienceSize ?? 0).toLocaleString()}
                      </p>
                    </div>
                    <div>
                      <p className="label-caps">Delivered</p>
                      <p className="stat-value mt-1">
                        {(stats?.notificationsSent ?? 0).toLocaleString()}
                      </p>
                    </div>
                    <div>
                      <p className="label-caps">Failed</p>
                      <p className="stat-value mt-1">
                        {(stats?.notificationsFailed ?? 0).toLocaleString()}
                      </p>
                    </div>
                    <div>
                      <p className="label-caps">Bookings ({stats?.attributionWindowDays ?? 14}d)</p>
                      <p className="stat-value-brand mt-1">
                        {(stats?.bookingsAttributed ?? 0).toLocaleString()}
                      </p>
                    </div>
                  </div>
                )}

                {!canSendNow && (
                  <p className="text-xs text-gray-500">
                    Event-driven — fires automatically when the trigger happens.
                  </p>
                )}
              </div>

              {canSendNow && (
                <div className="card">
                  <h3 className="mb-3 font-display text-lg font-bold">Audience sample</h3>
                  {!audience || audience.sample.length === 0 ? (
                    <p className="text-sm text-gray-500">No customers match this segment right now.</p>
                  ) : (
                    <ul className="divide-y divide-gray-100 text-sm">
                      {audience.sample.map((m) => (
                        <li key={m.customerId} className="flex justify-between gap-3 py-2">
                          <span>
                            <span className="font-medium text-gray-900">{m.fullName}</span>
                            <span className="ml-2 text-gray-500">{m.phone ?? 'no phone'}</span>
                          </span>
                          <span className="text-gray-500">
                            {m.totalVisits} visits · {m.segment}
                          </span>
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
              )}
            </>
          )}
        </div>
      </div>

      <Modal open={open} onClose={() => setOpen(false)} title={editing ? 'Edit rule' : 'New rule'}>
        <div className="space-y-4">
          {error && (
            <div className="rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">
              {error}
            </div>
          )}
          <label className="block">
            <span className="label-caps">Name</span>
            <input
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
            />
          </label>
          <div className="grid gap-4 sm:grid-cols-2">
            <label className="block">
              <span className="label-caps">Trigger</span>
              <select
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={form.trigger}
                onChange={(e) => setForm({ ...form, trigger: e.target.value })}
              >
                {triggers.map((t) => (
                  <option key={t} value={t}>
                    {TRIGGER_LABELS[t] ?? t}
                  </option>
                ))}
              </select>
            </label>
            <label className="block">
              <span className="label-caps">Action</span>
              <select
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={form.action}
                onChange={(e) => setForm({ ...form, action: e.target.value })}
              >
                {actions.map((a) => (
                  <option key={a} value={a}>
                    {ACTION_LABELS[a] ?? a}
                  </option>
                ))}
              </select>
            </label>
          </div>

          <p className="text-xs font-semibold uppercase tracking-wide text-gray-400">Conditions</p>
          <div className="grid gap-4 sm:grid-cols-2">
            <label className="block">
              <span className="label-caps">Customer segment</span>
              <select
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={form.targetSegment}
                onChange={(e) => setForm({ ...form, targetSegment: e.target.value })}
              >
                {segments.map((s) => (
                  <option key={s} value={s}>
                    {s}
                  </option>
                ))}
              </select>
            </label>
            <label className="block">
              <span className="label-caps">Branch</span>
              <select
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={form.branchId}
                onChange={(e) => setForm({ ...form, branchId: e.target.value, serviceId: '' })}
              >
                <option value="">Any branch</option>
                {branchList.map((b) => (
                  <option key={b.id} value={b.id}>
                    {b.name}
                  </option>
                ))}
              </select>
            </label>
            <label className="block">
              <span className="label-caps">Service</span>
              <select
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={form.serviceId}
                onChange={(e) => setForm({ ...form, serviceId: e.target.value })}
                disabled={!form.branchId}
              >
                <option value="">Any service</option>
                {services.map((s) => (
                  <option key={s.id} value={s.id}>
                    {s.name}
                  </option>
                ))}
              </select>
            </label>
            <label className="block">
              <span className="label-caps">Min spend (ETB)</span>
              <input
                type="number"
                min={0}
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={form.minSpendEtb}
                onChange={(e) => setForm({ ...form, minSpendEtb: e.target.value })}
                placeholder="Optional"
              />
            </label>
            <label className="block">
              <span className="label-caps">Min visit count</span>
              <input
                type="number"
                min={0}
                className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                value={form.minVisitCount}
                onChange={(e) => setForm({ ...form, minVisitCount: e.target.value })}
                placeholder="Optional"
              />
            </label>
            {needsDays && (
              <label className="block">
                <span className="label-caps">
                  {form.trigger === 'MEMBERSHIP_EXPIRING' ? 'Expiring within (days)' : 'Inactive days'}
                </span>
                <input
                  type="number"
                  min={1}
                  className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                  value={form.daysThreshold}
                  onChange={(e) => setForm({ ...form, daysThreshold: Number(e.target.value) })}
                />
              </label>
            )}
            {needsMilestone && (
              <label className="block">
                <span className="label-caps">Milestone visits</span>
                <input
                  type="number"
                  min={1}
                  className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                  value={form.loyaltyMilestoneVisits}
                  onChange={(e) => setForm({ ...form, loyaltyMilestoneVisits: e.target.value })}
                />
              </label>
            )}
            {needsRewardPoints && (
              <label className="block">
                <span className="label-caps">Loyalty points reward</span>
                <input
                  type="number"
                  min={1}
                  className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
                  value={form.loyaltyPointsReward}
                  onChange={(e) => setForm({ ...form, loyaltyPointsReward: e.target.value })}
                />
              </label>
            )}
          </div>

          <label className="block">
            <span className="label-caps">Message template (use {'{name}'}, {'{points}'})</span>
            <textarea
              className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2"
              rows={3}
              value={form.messageTemplate}
              onChange={(e) => setForm({ ...form, messageTemplate: e.target.value })}
            />
          </label>
          <label className="flex items-center gap-2 text-sm">
            <input
              type="checkbox"
              checked={form.active}
              onChange={(e) => setForm({ ...form, active: e.target.checked })}
            />
            Active
          </label>
          <div className="flex justify-end gap-2">
            <button type="button" className="btn-secondary" onClick={() => setOpen(false)}>
              Cancel
            </button>
            <button
              type="button"
              className="btn-primary"
              disabled={saving || !form.name}
              onClick={save}
            >
              {saving ? 'Saving…' : 'Save rule'}
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
}
