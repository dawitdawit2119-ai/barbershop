'use client';

import { Percent, Plus, Trash2 } from 'lucide-react';
import { useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { Modal } from '@/components/ui/Modal';
import { PermissionGate } from '@/components/PermissionGate';
import { useFetch } from '@/hooks/useFetch';
import type { PricingRule } from '@/lib/types';

const RULE_TYPES = ['WEEKEND_PEAK', 'VIP_BARBER', 'OFF_PEAK', 'PEAK_HOUR', 'PROMO'];

const emptyForm = {
  name: '',
  ruleType: 'PROMO',
  amountEtb: 50,
  amountType: 'FIXED',
  minBarberRating: 4.9,
  appliesWeekend: false,
  hourStart: 8,
  hourEnd: 11,
  active: true,
  priority: 10,
};

export default function PromotionsPage() {
  const { data, loading, reload } = useFetch(() => api.pricingRules(), []);
  const [open, setOpen] = useState(false);
  const [editing, setEditing] = useState<PricingRule | null>(null);
  const [form, setForm] = useState(emptyForm);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const rules = data ?? [];

  function openCreate() {
    setEditing(null);
    setForm(emptyForm);
    setError(null);
    setOpen(true);
  }

  function openEdit(rule: PricingRule) {
    setEditing(rule);
    setForm({
      name: rule.name,
      ruleType: rule.ruleType,
      amountEtb: Number(rule.amountEtb),
      amountType: rule.amountType,
      minBarberRating: rule.minBarberRating ?? 4.9,
      appliesWeekend: rule.appliesWeekend,
      hourStart: rule.hourStart ?? 8,
      hourEnd: rule.hourEnd ?? 11,
      active: rule.active,
      priority: rule.priority,
    });
    setError(null);
    setOpen(true);
  }

  async function save() {
    setSaving(true);
    setError(null);
    try {
      if (editing) {
        await api.updatePricingRule(editing.id, form);
      } else {
        await api.createPricingRule(form);
      }
      setOpen(false);
      reload();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to save');
    } finally {
      setSaving(false);
    }
  }

  async function remove(rule: PricingRule) {
    if (!confirm(`Delete promotion “${rule.name}”?`)) return;
    await api.deletePricingRule(rule.id);
    reload();
  }

  if (loading) return <LoadingGrid cards={2} variant="bento" />;

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Percent}
        title="Dynamic promotions"
        subtitle="Weekend peaks, VIP premiums, off-peak discounts, and campaigns"
        action={
          <PermissionGate permission="pricing.manage">
            <button type="button" className="btn-primary" onClick={openCreate}>
              <Plus size={16} />
              Add rule
            </button>
          </PermissionGate>
        }
      />

      <div className="card overflow-x-auto">
        {rules.length === 0 ? (
          <p className="text-sm text-gray-500">No pricing rules configured.</p>
        ) : (
          <table className="w-full min-w-[720px] text-left text-sm">
            <thead>
              <tr className="border-b text-gray-500">
                <th className="py-3 pr-4">Name</th>
                <th className="py-3 pr-4">Type</th>
                <th className="py-3 pr-4">Amount</th>
                <th className="py-3 pr-4">Priority</th>
                <th className="py-3 pr-4">Status</th>
                <th className="py-3">Actions</th>
              </tr>
            </thead>
            <tbody>
              {rules.map((rule) => (
                <tr key={rule.id} className="border-b border-gray-100">
                  <td className="py-3 pr-4 font-semibold text-gray-900">{rule.name}</td>
                  <td className="py-3 pr-4">{rule.ruleType}</td>
                  <td className="py-3 pr-4">
                    {rule.amountType === 'PERCENT' ? `${rule.amountEtb}%` : `${Number(rule.amountEtb).toLocaleString()} ETB`}
                  </td>
                  <td className="py-3 pr-4">{rule.priority}</td>
                  <td className="py-3 pr-4">
                    <Badge variant={rule.active ? 'success' : 'neutral'}>{rule.active ? 'Active' : 'Off'}</Badge>
                  </td>
                  <td className="py-3">
                    <PermissionGate permission="pricing.manage">
                      <div className="flex gap-3">
                        <button type="button" className="text-sm font-semibold text-brand-dark hover:underline" onClick={() => openEdit(rule)}>
                          Edit
                        </button>
                        <button type="button" className="text-sm text-red-600 hover:underline" onClick={() => remove(rule)}>
                          <Trash2 size={14} className="inline" /> Delete
                        </button>
                      </div>
                    </PermissionGate>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      <Modal open={open} onClose={() => setOpen(false)} title={editing ? 'Edit pricing rule' : 'New pricing rule'}>
        <div className="space-y-4">
          {error && <div className="rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{error}</div>}
          <label className="block">
            <span className="label-caps">Name</span>
            <input className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} />
          </label>
          <label className="block">
            <span className="label-caps">Rule type</span>
            <select className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2" value={form.ruleType} onChange={(e) => setForm({ ...form, ruleType: e.target.value })}>
              {RULE_TYPES.map((t) => <option key={t} value={t}>{t}</option>)}
            </select>
          </label>
          <div className="grid grid-cols-2 gap-3">
            <label className="block">
              <span className="label-caps">Amount</span>
              <input type="number" className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2" value={form.amountEtb} onChange={(e) => setForm({ ...form, amountEtb: Number(e.target.value) })} />
            </label>
            <label className="block">
              <span className="label-caps">Amount type</span>
              <select className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2" value={form.amountType} onChange={(e) => setForm({ ...form, amountType: e.target.value })}>
                <option value="FIXED">FIXED (ETB)</option>
                <option value="PERCENT">PERCENT</option>
              </select>
            </label>
          </div>
          {form.ruleType === 'VIP_BARBER' && (
            <label className="block">
              <span className="label-caps">Min barber rating</span>
              <input type="number" step="0.1" className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2" value={form.minBarberRating} onChange={(e) => setForm({ ...form, minBarberRating: Number(e.target.value) })} />
            </label>
          )}
          {(form.ruleType === 'OFF_PEAK' || form.ruleType === 'PEAK_HOUR') && (
            <div className="grid grid-cols-2 gap-3">
              <label className="block">
                <span className="label-caps">Hour start</span>
                <input type="number" min={0} max={23} className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2" value={form.hourStart} onChange={(e) => setForm({ ...form, hourStart: Number(e.target.value) })} />
              </label>
              <label className="block">
                <span className="label-caps">Hour end</span>
                <input type="number" min={1} max={24} className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2" value={form.hourEnd} onChange={(e) => setForm({ ...form, hourEnd: Number(e.target.value) })} />
              </label>
            </div>
          )}
          <label className="block">
            <span className="label-caps">Priority</span>
            <input type="number" className="mt-2 w-full rounded-xl border border-gray-200 px-3 py-2" value={form.priority} onChange={(e) => setForm({ ...form, priority: Number(e.target.value) })} />
          </label>
          <label className="flex items-center gap-2 text-sm">
            <input type="checkbox" checked={form.active} onChange={(e) => setForm({ ...form, active: e.target.checked })} />
            Active
          </label>
          <div className="flex justify-end gap-2">
            <button type="button" className="btn-secondary" onClick={() => setOpen(false)}>Cancel</button>
            <button type="button" className="btn-primary" disabled={saving || !form.name} onClick={save}>
              {saving ? 'Saving…' : 'Save rule'}
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
}
