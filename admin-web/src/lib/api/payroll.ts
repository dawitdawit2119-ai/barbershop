import { request } from '../http';
import type { PayrollRun } from '../types';

export const payrollApi = {
  payrollRuns: (branchId: string) =>
    request<PayrollRun[]>(`/payroll/runs?branchId=${branchId}`),
  payrollRun: (id: string) => request<PayrollRun>(`/payroll/runs/${id}`),
  createPayrollRun: (body: { branchId: string; periodStart: string; periodEnd: string }) =>
    request<PayrollRun>('/payroll/runs', { method: 'POST', body: JSON.stringify(body) }),
  recalculatePayrollRun: (id: string) =>
    request<PayrollRun>(`/payroll/runs/${id}/recalculate`, { method: 'POST' }),
  adjustPayrollLine: (
    runId: string,
    lineId: string,
    body: { adjustmentEtb: number; notes?: string },
  ) =>
    request<PayrollRun>(`/payroll/runs/${runId}/lines/${lineId}`, {
      method: 'PATCH',
      body: JSON.stringify(body),
    }),
  approvePayrollRun: (id: string) =>
    request<PayrollRun>(`/payroll/runs/${id}/approve`, { method: 'POST' }),
  markPayrollPaid: (id: string) =>
    request<PayrollRun>(`/payroll/runs/${id}/mark-paid`, { method: 'POST' }),
};
