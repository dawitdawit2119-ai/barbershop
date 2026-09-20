import { request } from '../http';
import type {
  BranchUtilization,
  ChairDto,
  DemandForecast,
  ExpenseItem,
  MarketingRule,
  MarketingCatalog,
  CampaignAudiencePreview,
  CampaignDispatchResult,
  CampaignStats,
  OrganizationFinancialSummary,
  PricingRule,
  SaasInvoice,
  SaasPlan,
  SaasSubscription,
  ShiftTemplate,
  TaxFiling,
  FinanceModuleScope,
} from '../types';

export const financeApi = {
  financeScope: () => request<FinanceModuleScope>('/finance/scope'),
  financeSummary: (start: string, end: string) =>
    request<OrganizationFinancialSummary>(`/finance/summary?start=${start}&end=${end}`),
  listExpenses: (start: string, end: string) =>
    request<ExpenseItem[]>(`/finance/expenses?start=${start}&end=${end}`),
  createExpense: (body: object) =>
    request<ExpenseItem>('/finance/expenses', { method: 'POST', body: JSON.stringify(body) }),
  deleteExpense: (id: string) => request<void>(`/finance/expenses/${id}`, { method: 'DELETE' }),
  taxFilings: () => request<TaxFiling[]>('/finance/tax-filings'),
  prepareTaxFiling: (periodStart: string, periodEnd: string) =>
    request<TaxFiling>('/finance/tax-filings/prepare', {
      method: 'POST',
      body: JSON.stringify({ periodStart, periodEnd }),
    }),
  markTaxFiled: (id: string) =>
    request<TaxFiling>(`/finance/tax-filings/${id}/file`, { method: 'POST' }),
  marketingRules: () => request<MarketingRule[]>('/marketing/rules'),
  marketingCatalog: () => request<MarketingCatalog>('/marketing/rules/catalog'),
  createMarketingRule: (body: object) =>
    request<MarketingRule>('/marketing/rules', { method: 'POST', body: JSON.stringify(body) }),
  updateMarketingRule: (id: string, body: object) =>
    request<MarketingRule>(`/marketing/rules/${id}`, { method: 'PUT', body: JSON.stringify(body) }),
  deleteMarketingRule: (id: string) => request<void>(`/marketing/rules/${id}`, { method: 'DELETE' }),
  campaignAudience: (ruleId: string) =>
    request<CampaignAudiencePreview>(`/marketing/rules/${ruleId}/audience`),
  dispatchCampaign: (ruleId: string) =>
    request<CampaignDispatchResult>(`/marketing/rules/${ruleId}/dispatch`, { method: 'POST' }),
  campaignStats: (ruleId: string) =>
    request<CampaignStats>(`/marketing/rules/${ruleId}/stats`),
  pricingRules: () => request<PricingRule[]>('/pricing/rules'),
  createPricingRule: (body: object) =>
    request<PricingRule>('/pricing/rules', { method: 'POST', body: JSON.stringify(body) }),
  updatePricingRule: (id: string, body: object) =>
    request<PricingRule>(`/pricing/rules/${id}`, { method: 'PUT', body: JSON.stringify(body) }),
  deletePricingRule: (id: string) => request<void>(`/pricing/rules/${id}`, { method: 'DELETE' }),
  demandForecast: (lookbackDays = 28) =>
    request<DemandForecast>(`/analytics/demand?lookbackDays=${lookbackDays}`),
  branchUtilization: (branchId: string) =>
    request<BranchUtilization>(`/operations/branches/${branchId}/utilization`),
  shiftTemplates: (branchId: string) =>
    request<ShiftTemplate[]>(`/operations/branches/${branchId}/shift-templates`),
  assignChair: (chairId: string, barberId: string) =>
    request<ChairDto>(`/operations/chairs/${chairId}/assign`, {
      method: 'POST',
      body: JSON.stringify({ barberId }),
    }),
  unassignChair: (chairId: string) =>
    request<ChairDto>(`/operations/chairs/${chairId}/unassign`, { method: 'POST' }),
  applyShiftTemplate: (templateId: string, barberId: string) =>
    request<{ daysApplied: number }>(`/operations/shift-templates/${templateId}/apply/${barberId}`, {
      method: 'POST',
    }),
  saasPlans: () => request<SaasPlan[]>('/saas/plans'),
  saasSubscription: () => request<SaasSubscription>('/saas/subscription'),
  saasInvoices: () => request<SaasInvoice[]>('/saas/invoices'),
  saasCheckout: (planId: string, customerEmail?: string) =>
    request<{ checkoutUrl: string; txRef: string; amountEtb: number; planName: string }>('/saas/checkout', {
      method: 'POST',
      body: JSON.stringify({ planId, customerEmail }),
    }),
};
