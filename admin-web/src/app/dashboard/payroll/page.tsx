'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { Banknote, CheckCircle2, Lock, RefreshCw, Calculator } from 'lucide-react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { Modal } from '@/components/ui/Modal';
import { useErp } from '@/contexts/ErpContext';
import type { PayrollLine, PayrollRun } from '@/lib/types';

const FLOW = ['Period', 'Calculate', 'Review', 'Approve', 'Pay', 'Lock'] as const;

function fmt(n: number | undefined | null) {
  return (n ?? 0).toLocaleString(undefined, { maximumFractionDigits: 2 });
}

function statusVariant(status: string): 'neutral' | 'info' | 'success' | 'warning' {
  if (status === 'PAID') return 'success';
  if (status === 'APPROVED') return 'info';
  if (status === 'DRAFT') return 'warning';
  return 'neutral';
}

function flowStepIndex(run: PayrollRun | null): number {
  if (!run) return 0;
  if (run.status === 'PAID' || run.locked) return 5;
  if (run.status === 'APPROVED') return 4;
  if (run.status === 'DRAFT') return 2;
  return 1;
}

function isoDate(d: Date) {
  return d.toISOString().slice(0, 10);
}

export default function PayrollPage() {
  const { selectedBranchId } = useErp();
  const [runs, setRuns] = useState<PayrollRun[]>([]);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [generateOpen, setGenerateOpen] = useState(false);
  const defaultEnd = useMemo(() => isoDate(new Date()), []);
  const defaultStart = useMemo(() => {
    const d = new Date();
    d.setDate(d.getDate() - 30);
    return isoDate(d);
  }, []);
  const [periodStart, setPeriodStart] = useState(defaultStart);
  const [periodEnd, setPeriodEnd] = useState(defaultEnd);

  const [adjustLine, setAdjustLine] = useState<PayrollLine | null>(null);
  const [adjustmentEtb, setAdjustmentEtb] = useState('0');
  const [adjustmentNotes, setAdjustmentNotes] = useState('');

  const load = useCallback(async () => {
    if (!selectedBranchId) return;
    setLoading(true);
    setError(null);
    try {
      const list = await api.payrollRuns(selectedBranchId);
      setRuns(list);
      setSelectedId((prev) => {
        if (prev && list.some((r) => r.id === prev)) return prev;
        return list[0]?.id ?? null;
      });
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load payroll');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId]);

  useEffect(() => {
    load();
  }, [load]);

  const selected = useMemo(
    () => runs.find((r) => r.id === selectedId) ?? null,
    [runs, selectedId],
  );

  const overview = useMemo(() => {
    const drafts = runs.filter((r) => r.status === 'DRAFT').length;
    const approved = runs.filter((r) => r.status === 'APPROVED').length;
    const paid = runs.filter((r) => r.status === 'PAID');
    const paidTotal = paid.reduce((s, r) => s + (r.totalEtb ?? 0), 0);
    return { drafts, approved, paidCount: paid.length, paidTotal };
  }, [runs]);

  async function generate() {
    if (!selectedBranchId) return;
    setBusy(true);
    setError(null);
    try {
      const run = await api.createPayrollRun({
        branchId: selectedBranchId,
        periodStart,
        periodEnd,
      });
      setGenerateOpen(false);
      await load();
      setSelectedId(run.id);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not generate payroll');
    } finally {
      setBusy(false);
    }
  }

  async function act(
    action: 'recalculate' | 'approve' | 'pay',
  ) {
    if (!selected) return;
    setBusy(true);
    setError(null);
    try {
      let next: PayrollRun;
      if (action === 'recalculate') next = await api.recalculatePayrollRun(selected.id);
      else if (action === 'approve') next = await api.approvePayrollRun(selected.id);
      else next = await api.markPayrollPaid(selected.id);
      setRuns((prev) => prev.map((r) => (r.id === next.id ? next : r)));
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Action failed');
    } finally {
      setBusy(false);
    }
  }

  async function saveAdjustment() {
    if (!selected || !adjustLine) return;
    setBusy(true);
    setError(null);
    try {
      const next = await api.adjustPayrollLine(selected.id, adjustLine.id, {
        adjustmentEtb: Number(adjustmentEtb) || 0,
        notes: adjustmentNotes.trim() || undefined,
      });
      setRuns((prev) => prev.map((r) => (r.id === next.id ? next : r)));
      setAdjustLine(null);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Adjustment failed');
    } finally {
      setBusy(false);
    }
  }

  if (!selectedBranchId) {
    return <div className="card text-gray-500">Select a branch to manage payroll.</div>;
  }
  if (loading) return <LoadingGrid cards={3} variant="bento" />;

  const step = flowStepIndex(selected);

  return (
    <div className="animate-fade-in space-y-8">
      <PageHeader
        icon={Banknote}
        title="Payroll"
        subtitle="Period → calculate → review → approve → pay → lock. Paid runs cannot be recalculated."
        badge={<Badge variant="brand">{runs.length} runs</Badge>}
        action={
          <div className="flex flex-wrap gap-2">
            <button type="button" className="btn-secondary" onClick={load} disabled={busy}>
              <RefreshCw size={16} />
              Refresh
            </button>
            <button type="button" className="btn-primary" onClick={() => setGenerateOpen(true)}>
              <Calculator size={16} />
              Generate payroll
            </button>
          </div>
        }
      />

      {error && (
        <div className="rounded-2xl border border-rose-200 bg-rose-50 px-4 py-3 text-sm text-rose-700">
          {error}
        </div>
      )}

      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <div className="card border-l-4 border-l-amber-500">
          <p className="label-caps">Drafts</p>
          <p className="stat-value mt-2">{overview.drafts}</p>
        </div>
        <div className="card border-l-4 border-l-sky-500">
          <p className="label-caps">Awaiting pay</p>
          <p className="stat-value mt-2">{overview.approved}</p>
        </div>
        <div className="card border-l-4 border-l-emerald-500">
          <p className="label-caps">Paid runs</p>
          <p className="stat-value mt-2">{overview.paidCount}</p>
        </div>
        <div className="card border-l-4 border-l-brand">
          <p className="label-caps">Paid total</p>
          <p className="stat-value-brand mt-2">{fmt(overview.paidTotal)} ETB</p>
        </div>
      </div>

      <div className="grid gap-6 lg:grid-cols-[280px_1fr]">
        <div className="space-y-2">
          <h2 className="font-display text-lg font-bold">Pay periods</h2>
          {runs.length === 0 ? (
            <EmptyState
              icon={Banknote}
              title="No payroll history"
              description="Generate a pay period to calculate commissions, salaries, and chair rent."
            />
          ) : (
            <ul className="space-y-2">
              {runs.map((run) => (
                <li key={run.id}>
                  <button
                    type="button"
                    onClick={() => setSelectedId(run.id)}
                    className={`w-full rounded-2xl border px-4 py-3 text-left transition ${
                      selectedId === run.id
                        ? 'border-brand bg-amber-50'
                        : 'border-gray-200 bg-white hover:border-gray-300'
                    }`}
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-sm font-semibold text-gray-900">
                        {run.periodStart} → {run.periodEnd}
                      </span>
                      <Badge variant={statusVariant(run.status)}>
                        {run.locked ? 'Locked' : run.status}
                      </Badge>
                    </div>
                    <p className="mt-1 text-sm text-gray-500">{fmt(run.totalEtb)} ETB</p>
                  </button>
                </li>
              ))}
            </ul>
          )}
        </div>

        <div className="space-y-6">
          {!selected ? (
            <div className="card text-sm text-gray-500">Select a pay period to review.</div>
          ) : (
            <>
              <div className="card space-y-4">
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div>
                    <h2 className="font-display text-xl font-bold text-gray-900">
                      {selected.periodStart} → {selected.periodEnd}
                    </h2>
                    <p className="mt-1 text-sm text-gray-500">
                      {selected.lines.length} barbers · {fmt(selected.totalEtb)} ETB total
                      {selected.lockedAt
                        ? ` · locked ${new Date(selected.lockedAt).toLocaleString()}`
                        : ''}
                    </p>
                  </div>
                  <Badge variant={statusVariant(selected.status)}>
                    {selected.locked ? (
                      <span className="inline-flex items-center gap-1">
                        <Lock size={12} /> PAID · locked
                      </span>
                    ) : (
                      selected.status
                    )}
                  </Badge>
                </div>

                <ol className="flex flex-wrap gap-2">
                  {FLOW.map((label, i) => (
                    <li
                      key={label}
                      className={`rounded-full px-3 py-1 text-xs font-semibold ${
                        i <= step
                          ? 'bg-brand text-white'
                          : 'bg-gray-100 text-gray-500'
                      }`}
                    >
                      {label}
                    </li>
                  ))}
                </ol>

                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4 text-sm">
                  <div>
                    <p className="text-gray-500">Commissions</p>
                    <p className="font-semibold">{fmt(selected.totalCommissionEtb)} ETB</p>
                  </div>
                  <div>
                    <p className="text-gray-500">Salaries</p>
                    <p className="font-semibold">{fmt(selected.totalSalaryEtb)} ETB</p>
                  </div>
                  <div>
                    <p className="text-gray-500">Chair rent (shop)</p>
                    <p className="font-semibold">{fmt(selected.totalChairRentEtb)} ETB</p>
                  </div>
                  <div>
                    <p className="text-gray-500">Adjustments</p>
                    <p className="font-semibold">{fmt(selected.totalAdjustmentsEtb)} ETB</p>
                  </div>
                </div>

                <div className="flex flex-wrap gap-2">
                  {selected.status === 'DRAFT' && (
                    <>
                      <button
                        type="button"
                        className="btn-secondary"
                        disabled={busy}
                        onClick={() => act('recalculate')}
                      >
                        Recalculate
                      </button>
                      <button
                        type="button"
                        className="btn-primary"
                        disabled={busy}
                        onClick={() => act('approve')}
                      >
                        <CheckCircle2 size={16} />
                        Approve
                      </button>
                    </>
                  )}
                  {selected.status === 'APPROVED' && (
                    <button
                      type="button"
                      className="btn-primary"
                      disabled={busy}
                      onClick={() => act('pay')}
                    >
                      <Banknote size={16} />
                      Mark paid &amp; lock
                    </button>
                  )}
                  {selected.locked && (
                    <p className="text-sm text-gray-500">
                      This period is locked. Create a new period instead of regenerating.
                    </p>
                  )}
                </div>
              </div>

              <div className="card overflow-x-auto">
                <h3 className="mb-4 font-display text-lg font-bold">Barber breakdown</h3>
                <table className="w-full min-w-[720px] text-left text-sm">
                  <thead>
                    <tr className="border-b border-gray-200 text-xs uppercase tracking-wide text-gray-500">
                      <th className="py-2 pr-3 font-semibold">Barber</th>
                      <th className="py-2 pr-3 font-semibold">Type</th>
                      <th className="py-2 pr-3 font-semibold text-right">Revenue</th>
                      <th className="py-2 pr-3 font-semibold text-right">Commission</th>
                      <th className="py-2 pr-3 font-semibold text-right">Salary</th>
                      <th className="py-2 pr-3 font-semibold text-right">Chair rent</th>
                      <th className="py-2 pr-3 font-semibold text-right">Adj.</th>
                      <th className="py-2 pr-3 font-semibold text-right">Payout</th>
                      <th className="py-2 font-semibold" />
                    </tr>
                  </thead>
                  <tbody>
                    {selected.lines.map((line) => (
                      <tr key={line.id} className="border-b border-gray-100">
                        <td className="py-3 pr-3 font-medium text-gray-900">{line.barberName}</td>
                        <td className="py-3 pr-3 text-gray-600">
                          {(line.compensationType ?? line.notes ?? '—').replaceAll('_', ' ')}
                        </td>
                        <td className="py-3 pr-3 text-right tabular-nums">{fmt(line.revenueEtb)}</td>
                        <td className="py-3 pr-3 text-right tabular-nums">{fmt(line.commissionEtb)}</td>
                        <td className="py-3 pr-3 text-right tabular-nums">{fmt(line.salaryEtb)}</td>
                        <td className="py-3 pr-3 text-right tabular-nums">{fmt(line.chairRentEtb)}</td>
                        <td className="py-3 pr-3 text-right tabular-nums">{fmt(line.adjustmentEtb)}</td>
                        <td className="py-3 pr-3 text-right font-semibold tabular-nums">
                          {fmt(line.amountEtb)}
                        </td>
                        <td className="py-3 text-right">
                          {selected.status === 'DRAFT' && (
                            <button
                              type="button"
                              className="text-sm font-semibold text-brand-dark hover:underline"
                              onClick={() => {
                                setAdjustLine(line);
                                setAdjustmentEtb(String(line.adjustmentEtb ?? 0));
                                setAdjustmentNotes(line.notes ?? '');
                              }}
                            >
                              Adjust
                            </button>
                          )}
                        </td>
                      </tr>
                    ))}
                    {selected.lines.length === 0 && (
                      <tr>
                        <td colSpan={9} className="py-6 text-center text-gray-500">
                          No barbers on this run.
                        </td>
                      </tr>
                    )}
                  </tbody>
                </table>
              </div>
            </>
          )}
        </div>
      </div>

      <Modal open={generateOpen} onClose={() => setGenerateOpen(false)} title="Generate payroll">
        <div className="space-y-4">
          <p className="text-sm text-gray-600">
            Calculates commissions, fixed salaries, hybrid, and chair rent for every barber in
            this branch. Overlaps with approved or paid periods are blocked.
          </p>
          <FormField label="Period start">
            <Input type="date" value={periodStart} onChange={(e) => setPeriodStart(e.target.value)} />
          </FormField>
          <FormField label="Period end">
            <Input type="date" value={periodEnd} onChange={(e) => setPeriodEnd(e.target.value)} />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={generate}>
            Calculate draft
          </button>
        </div>
      </Modal>

      <Modal
        open={adjustLine !== null}
        onClose={() => setAdjustLine(null)}
        title={`Adjust · ${adjustLine?.barberName ?? ''}`}
      >
        <div className="space-y-4">
          <p className="text-sm text-gray-600">
            Adjustments apply only while the run is DRAFT. They are preserved if you recalculate.
          </p>
          <FormField label="Adjustment (ETB)">
            <Input
              value={adjustmentEtb}
              onChange={(e) => setAdjustmentEtb(e.target.value)}
              inputMode="decimal"
            />
          </FormField>
          <FormField label="Notes">
            <Input value={adjustmentNotes} onChange={(e) => setAdjustmentNotes(e.target.value)} />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={saveAdjustment}>
            Save adjustment
          </button>
        </div>
      </Modal>
    </div>
  );
}
