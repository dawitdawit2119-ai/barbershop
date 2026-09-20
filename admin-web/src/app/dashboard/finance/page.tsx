'use client';

import { Wallet } from 'lucide-react';
import { useMemo, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { useFetch } from '@/hooks/useFetch';
import type { ExpenseItem, TaxFiling } from '@/lib/types';

const SCOPE_AREAS = [
  'Revenue',
  'Expenses',
  'Payments',
  'Refunds',
  'Commissions',
  'Payroll',
  'Branch profitability',
  'Cash reconciliation',
  'Tax-related records',
  'Financial reports',
] as const;

const EXTERNAL_TAX_NOTE =
  'External tax filing (government e-filing) is unsupported until a tax-authority integration is available. Marking a record as filed only updates your internal books.';

function statusLabel(status: string) {
  if (status === 'FILED') return 'Recorded (internal)';
  if (status === 'DRAFT') return 'Draft';
  return status;
}

export default function FinancePage() {
  const defaultEnd = useMemo(() => new Date().toISOString().slice(0, 10), []);
  const defaultStart = useMemo(() => {
    const d = new Date();
    d.setDate(d.getDate() - 30);
    return d.toISOString().slice(0, 10);
  }, []);

  const [start, setStart] = useState(defaultStart);
  const [end, setEnd] = useState(defaultEnd);
  const [expenseForm, setExpenseForm] = useState({ category: 'RENT', description: '', amountEtb: 0 });
  const [savingExpense, setSavingExpense] = useState(false);

  const { data, loading, reload } = useFetch(() => api.financeSummary(start, end), [start, end]);
  const { data: expenses, reload: reloadExpenses } = useFetch(() => api.listExpenses(start, end), [start, end]);
  const { data: filings, reload: reloadFilings } = useFetch(() => api.taxFilings(), []);

  async function addExpense() {
    setSavingExpense(true);
    try {
      await api.createExpense({
        category: expenseForm.category,
        description: expenseForm.description,
        amountEtb: expenseForm.amountEtb,
        expenseDate: end,
        taxDeductible: true,
      });
      setExpenseForm({ category: 'RENT', description: '', amountEtb: 0 });
      reloadExpenses();
      reload();
    } finally {
      setSavingExpense(false);
    }
  }

  async function prepareFiling() {
    await api.prepareTaxFiling(start, end);
    reloadFilings();
  }

  async function fileTax(filing: TaxFiling) {
    await api.markTaxFiled(filing.id);
    reloadFilings();
  }

  function exportCsv() {
    if (!data) return;
    const rows = [
      ['Branch', 'Orders', 'Net Revenue', 'Tax', 'Tips', 'Procurement', 'Commissions', 'Est. Profit'],
      ...data.branches.map((b) => [
        b.branchName,
        String(b.orderCount),
        String(b.netRevenueEtb),
        String(b.taxEtb ?? 0),
        String(b.tipsEtb),
        String(b.procurementCostsEtb),
        String(b.estimatedCommissionsEtb),
        String(b.estimatedProfitEtb),
      ]),
    ];
    const csv = rows.map((r) => r.join(',')).join('\n');
    const blob = new Blob([csv], { type: 'text/csv' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `finance-${start}-${end}.csv`;
    a.click();
    URL.revokeObjectURL(url);
  }

  if (loading || !data) return <LoadingGrid cards={3} variant="bento" />;

  const expenseList: ExpenseItem[] = expenses ?? [];
  const filingList: TaxFiling[] = filings ?? [];

  return (
    <div className="animate-fade-in space-y-8">
      <PageHeader
        icon={Wallet}
        title="Finance"
        subtitle="Operational shop finance — revenue, costs, and reports. Not a full accounting package."
      />

      <div className="rounded-2xl border border-gray-200 bg-gray-50 px-4 py-3 text-sm text-gray-700">
        <p className="font-medium text-gray-900">In scope</p>
        <p className="mt-1 text-gray-600">{SCOPE_AREAS.join(' · ')}</p>
        <p className="mt-3 text-xs text-gray-500">
          Payments, refunds, commissions, payroll, and cash reconciliation also live in their own
          ops screens (Payments, Staff, Payroll, POS). SaaS billing under Billing is platform
          subscription — not shop books.
        </p>
      </div>

      <div className="grid max-w-xl gap-4 sm:grid-cols-3">
        <FormField label="Start">
          <Input type="date" value={start} onChange={(e) => setStart(e.target.value)} />
        </FormField>
        <FormField label="End">
          <Input type="date" value={end} onChange={(e) => setEnd(e.target.value)} />
        </FormField>
        <div className="flex items-end gap-2">
          <button type="button" className="btn-secondary flex-1" onClick={() => { reload(); reloadExpenses(); }}>Refresh</button>
          <button type="button" className="btn-primary flex-1" onClick={exportCsv}>Export CSV</button>
        </div>
      </div>

      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6">
        <div className="card border-l-4 border-l-brand">
          <p className="label-caps">Net revenue</p>
          <p className="stat-value-brand mt-2">{data.netRevenueEtb.toLocaleString()} ETB</p>
        </div>
        <div className="card border-l-4 border-l-sky-500">
          <p className="label-caps">Tax collected</p>
          <p className="stat-value mt-2">{(data.taxEtb ?? 0).toLocaleString()} ETB</p>
        </div>
        <div className="card border-l-4 border-l-emerald-500">
          <p className="label-caps">Tips</p>
          <p className="stat-value mt-2">{data.tipsEtb.toLocaleString()} ETB</p>
        </div>
        <div className="card border-l-4 border-l-amber-500">
          <p className="label-caps">OpEx</p>
          <p className="stat-value mt-2">{(data.operatingExpensesEtb ?? 0).toLocaleString()} ETB</p>
        </div>
        <div className="card border-l-4 border-l-rose-500">
          <p className="label-caps">Procurement</p>
          <p className="stat-value mt-2">{data.procurementCostsEtb.toLocaleString()} ETB</p>
        </div>
        <div className="card border-l-4 border-l-violet-500">
          <p className="label-caps">Est. profit</p>
          <p className="stat-value mt-2">{data.estimatedProfitEtb.toLocaleString()} ETB</p>
        </div>
      </div>

      <div className="space-y-4">
        <h2 className="font-display text-lg font-bold">Branch profitability</h2>
        {data.branches.map((branch) => (
          <div key={branch.branchId} className="card flex flex-wrap items-center justify-between gap-4">
            <div>
              <p className="font-display font-bold">{branch.branchName}</p>
              <p className="text-sm text-gray-500">{branch.orderCount} orders</p>
            </div>
            <div className="text-right">
              <p className="text-sm text-gray-500">Net revenue</p>
              <p className="font-bold text-brand-dark">{branch.netRevenueEtb.toLocaleString()} ETB</p>
            </div>
          </div>
        ))}
      </div>

      <div className="card space-y-4">
        <h2 className="font-display text-lg font-bold">Operating expenses</h2>
        <div className="grid gap-3 sm:grid-cols-4">
          <select className="rounded-xl border border-gray-200 px-3 py-2 text-sm" value={expenseForm.category} onChange={(e) => setExpenseForm({ ...expenseForm, category: e.target.value })}>
            {['RENT', 'UTILITIES', 'PAYROLL', 'SUPPLIES', 'MARKETING', 'OTHER'].map((c) => (
              <option key={c} value={c}>{c}</option>
            ))}
          </select>
          <input className="rounded-xl border border-gray-200 px-3 py-2 text-sm sm:col-span-2" placeholder="Description" value={expenseForm.description} onChange={(e) => setExpenseForm({ ...expenseForm, description: e.target.value })} />
          <input type="number" className="rounded-xl border border-gray-200 px-3 py-2 text-sm" placeholder="Amount ETB" value={expenseForm.amountEtb || ''} onChange={(e) => setExpenseForm({ ...expenseForm, amountEtb: Number(e.target.value) })} />
        </div>
        <button type="button" className="btn-primary" disabled={savingExpense || expenseForm.amountEtb <= 0} onClick={addExpense}>
          {savingExpense ? 'Saving…' : 'Add expense'}
        </button>
        <ul className="space-y-2 text-sm">
          {expenseList.map((e) => (
            <li key={e.id} className="flex justify-between border-b border-gray-100 py-2">
              <span>{e.expenseDate} · {e.category} · {e.description || '—'}</span>
              <span className="font-semibold">{Number(e.amountEtb).toLocaleString()} ETB</span>
            </li>
          ))}
          {expenseList.length === 0 && <li className="text-gray-500">No expenses in this period.</li>}
        </ul>
      </div>

      <div className="card space-y-4">
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div>
            <h2 className="font-display text-lg font-bold">Tax-related records</h2>
            <p className="mt-1 max-w-2xl text-sm text-gray-600">{EXTERNAL_TAX_NOTE}</p>
          </div>
          <button type="button" className="btn-secondary shrink-0" onClick={prepareFiling}>
            Prepare record
          </button>
        </div>
        <ul className="space-y-2 text-sm">
          {filingList.map((f) => (
            <li key={f.id} className="flex flex-wrap items-center justify-between gap-2 border-b border-gray-100 py-2">
              <span>
                {f.periodStart} → {f.periodEnd} · due {Number(f.taxDueEtb).toLocaleString()} ETB ·{' '}
                {statusLabel(f.status)}
              </span>
              {f.status === 'DRAFT' && (
                <button
                  type="button"
                  className="text-sm font-semibold text-brand-dark hover:underline"
                  onClick={() => fileTax(f)}
                  title={f.externalFilingNote ?? EXTERNAL_TAX_NOTE}
                >
                  Mark recorded
                </button>
              )}
            </li>
          ))}
          {filingList.length === 0 && (
            <li className="text-gray-500">No tax records yet. Prepare one from the selected date range.</li>
          )}
        </ul>
      </div>
    </div>
  );
}
