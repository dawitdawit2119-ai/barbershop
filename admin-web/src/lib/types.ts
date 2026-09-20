export interface AuthSession {
  token: string;
  refreshToken?: string;
  userId: string;
  email: string;
  role: string;
  organizationId?: string;
  branchId?: string;
  customerId?: string;
  permissions?: string[];
  /** True while a platform super-admin is viewing the tenant as this user. */
  supportSession?: boolean;
  impersonatorEmail?: string;
  supportSessionId?: string;
}

export interface ErpContext {
  organization: { id: string; name: string };
  currentUser: ErpUser;
  permissions: string[];
  roles: ErpRole[];
  branches: ErpBranch[];
  permissionCatalog: ErpPermission[];
  subscription?: SaasSubscriptionSummary;
}

export interface SaasSubscriptionSummary {
  planName: string;
  status: string;
  activeBranches: number;
  maxBranches: number;
  activeBarbers: number;
  maxBarbers: number;
}

export interface SaasPlan {
  id: string;
  name: string;
  maxBranches: number;
  maxBarbers: number;
  maxCustomers: number;
  monthlyPriceEtb: number;
  featurePos: boolean;
  featureInventory: boolean;
  featureAi: boolean;
  featureAnalytics: boolean;
}

export interface SaasSubscription {
  organizationId: string;
  planId: string;
  planName: string;
  status: string;
  trialEndsAt?: string;
  currentPeriodStart?: string;
  currentPeriodEnd?: string;
  graceEndsAt?: string;
  monthlyPriceEtb: number;
  maxBranches: number;
  maxBarbers: number;
  maxCustomers: number;
  featurePos: boolean;
  featureInventory: boolean;
  featureAi: boolean;
  featureAnalytics: boolean;
  activeBranches: number;
  activeBarbers: number;
}

export interface PlatformTenant {
  organizationId: string;
  organizationName: string;
  createdAt?: string;
  ownerEmail?: string;
  planId?: string;
  planName: string;
  status: string;
  trialEndsAt?: string;
  currentPeriodEnd?: string;
  graceEndsAt?: string;
  activeBranches: number;
  activeBarbers: number;
  maxBranches: number;
  maxBarbers: number;
}

export interface PlatformStaffMember {
  id: string;
  email: string;
  role: string;
  active: boolean;
}

export interface PlatformTenantDetail {
  summary: PlatformTenant;
  staffCount: number;
  staff: PlatformStaffMember[];
  invoices: SaasInvoice[];
  recentAudit: AuditLogEntry[];
}

export interface SaasInvoice {
  id: string;
  amountEtb: number;
  status: string;
  chapaTxRef?: string;
  paidAt?: string;
  createdAt: string;
  planName?: string;
  plan?: { name: string };
}

export interface ErpUser {
  id: string;
  email: string;
  displayName?: string;
  role: string;
  roleId?: string;
  roleName?: string;
  branchId?: string;
  branchName?: string;
  barberId?: string;
  active: boolean;
}

export interface ErpRole {
  id: string;
  code: string;
  name: string;
  description?: string;
  system: boolean;
  permissions: string[];
}

export interface ErpPermission {
  code: string;
  module: string;
  label: string;
  description?: string;
}

export interface ErpBranch {
  id: string;
  name: string;
  area: string;
  locationCity: string;
  chairsCount: number;
  active: boolean;
  latitude?: number;
  longitude?: number;
}

export interface BranchOverview {
  id: string;
  name: string;
  area: string;
  chairsCount: number;
  todayRevenueEtb: number;
  appointmentsToday: number;
  completedToday: number;
  queueSize: number;
}

export interface OrganizationOverview {
  totalRevenueEtb: number;
  totalBookings: number;
  branches: BranchOverview[];
}

export interface LiveShopStatus {
  branchName: string;
  totalChairs: number;
  activeChairs: number;
  todayRevenueEtb: number;
  completedToday: number;
  barbers: { barberId: string; name: string; currentStatus: string; currentCustomerName?: string }[];
  queue: {
    id: string;
    customerName: string;
    customerPhone?: string;
    queueNumber: number;
    status: string;
    estimatedWaitMinutes: number;
  }[];
}

export interface ManualPayment {
  id: string;
  customerName: string;
  senderPhone?: string;
  transactionReference: string;
  amountEtb: number;
  paymentMethod: string;
  status: string;
}

export interface InventoryItem {
  id: string;
  name: string;
  category?: string;
  quantity: number;
  lowStockThreshold?: number;
  minThreshold?: number;
  unit: string;
  priceEtb?: number;
  lowStock?: boolean;
}

export interface StaffPayout {
  barberId?: string;
  barberName: string;
  compensationType: string;
  totalRevenueGenerated: number;
  commissionEtb?: number;
  salaryEtb?: number;
  chairRentEtb?: number;
  calculatedPayout: number;
  shopNetShare?: number;
}

export interface PayrollLine {
  id: string;
  barberId: string;
  barberName: string;
  compensationType?: string;
  revenueEtb: number;
  commissionEtb: number;
  salaryEtb: number;
  chairRentEtb: number;
  adjustmentEtb: number;
  shopShareEtb: number;
  amountEtb: number;
  notes?: string;
}

export interface PayrollRun {
  id: string;
  organizationId: string;
  branchId: string;
  periodStart: string;
  periodEnd: string;
  status: 'DRAFT' | 'APPROVED' | 'PAID' | string;
  locked: boolean;
  totalEtb: number;
  totalCommissionEtb: number;
  totalSalaryEtb: number;
  totalChairRentEtb: number;
  totalAdjustmentsEtb: number;
  createdAt?: string;
  approvedAt?: string;
  paidAt?: string;
  lockedAt?: string;
  lines: PayrollLine[];
}

export interface NotificationLog {
  id: string;
  recipientPhone: string;
  channel: string;
  messageType: string;
  payload: string;
  status: string;
  sentAt?: string;
}

export interface PurchaseOrderLine {
  id: string;
  quantityOrdered: number;
  unitCostEtb: number;
  lineTotalEtb: number;
}

export interface PurchaseOrder {
  id: string;
  quantityOrdered?: number;
  unitCostEtb?: number;
  totalCostEtb: number;
  status: string;
  lines?: PurchaseOrderLine[];
}

export interface Supplier {
  id: string;
  name: string;
  phone: string;
}

export interface ReviewSummary {
  id: string;
  appointmentId?: string;
  barberId?: string;
  barberName: string;
  customerName: string;
  haircutRating?: number;
  cleanlinessRating?: number;
  waitTimeRating?: number;
  overallRating: number;
  comment?: string;
  ownerResponse?: string;
  status?: string;
  createdAt?: string;
  editedAt?: string;
  editable?: boolean;
  editWindowHoursRemaining?: number | null;
}

export interface CustomerProfile {
  id: string;
  fullName: string;
  phone: string;
  totalVisits: number;
  averageSpendEtb: number;
  lifetimeValueEtb: number;
  favoriteBarberName?: string;
  favoriteServiceName?: string;
  lastVisitAt?: string;
  cancellationCount: number;
  noShowCount: number;
  segment: string;
  loyaltyTier: string;
  loyaltyPoints: number;
}

export interface SegmentSummary {
  segment: string;
  count: number;
  description: string;
}

export interface BranchPnLReport {
  branchId: string;
  branchName: string;
  grossRevenueEtb: number;
  tipsEtb: number;
  discountsEtb: number;
  taxEtb: number;
  netRevenueEtb: number;
  procurementCostsEtb: number;
  estimatedCommissionsEtb: number;
  estimatedProfitEtb: number;
  orderCount: number;
}

export interface OrganizationFinancialSummary {
  grossRevenueEtb: number;
  tipsEtb: number;
  discountsEtb: number;
  taxEtb: number;
  netRevenueEtb: number;
  procurementCostsEtb: number;
  operatingExpensesEtb?: number;
  estimatedCommissionsEtb: number;
  estimatedProfitEtb: number;
  branches: BranchPnLReport[];
}

export interface SettingsSnapshot {
  organizationId: string;
  values: Record<string, string>;
}

export interface MarketingRule {
  id: string;
  name: string;
  /** Preferred trigger key */
  trigger?: string;
  /** Preferred action key */
  action?: string;
  ruleType: string;
  targetSegment: string;
  channel: string;
  messageTemplate: string;
  daysThreshold: number;
  branchId?: string | null;
  serviceId?: string | null;
  minSpendEtb?: number | null;
  minVisitCount?: number | null;
  loyaltyMilestoneVisits?: number | null;
  loyaltyPointsReward?: number | null;
  active: boolean;
}

export interface MarketingCatalog {
  triggers: string[];
  actions: string[];
  segments: string[];
}

export interface CampaignAudiencePreview {
  ruleId: string;
  ruleName: string;
  targetSegment: string;
  channel: string;
  audienceSize: number;
  sample: Array<{
    customerId: string;
    fullName: string;
    phone?: string;
    segment: string;
    lastVisitAt?: string;
    totalVisits: number;
  }>;
}

export interface CampaignDispatchResult {
  ruleId: string;
  audienceSize: number;
  sent: number;
  failed: number;
  skippedNoPhone: number;
  skippedUpcoming: number;
}

export interface CampaignStats {
  ruleId: string;
  ruleName: string;
  targetSegment: string;
  channel: string;
  audienceSize: number;
  notificationsSent: number;
  notificationsFailed: number;
  bookingsAttributed: number;
  attributionWindowDays: number;
}

export interface PricingRule {
  id: string;
  name: string;
  ruleType: string;
  amountEtb: number;
  amountType: string;
  minBarberRating?: number;
  appliesWeekend: boolean;
  hourStart?: number;
  hourEnd?: number;
  startsAt?: string;
  endsAt?: string;
  active: boolean;
  priority: number;
}

export interface DemandHeatCell {
  dayOfWeek: number;
  dayLabel: string;
  hour: number;
  bookings: number;
  intensity: number;
}

export interface DemandPeakWindow {
  dayOfWeek: number;
  dayLabel: string;
  hour: number;
  bookings: number;
  recommendation: string;
}

export interface DemandForecast {
  organizationId: string;
  from: string;
  to: string;
  totalBookings: number;
  heatmap: DemandHeatCell[];
  peakWindows: DemandPeakWindow[];
  quietWindows: DemandPeakWindow[];
}

export interface ChairDto {
  id: string;
  branchId: string;
  label: string;
  sortOrder: number;
  active: boolean;
  status: string;
  assignedBarberId?: string;
  assignedBarberName?: string;
  currentCustomerName?: string;
}

export interface ShiftTemplate {
  id: string;
  branchId: string;
  name: string;
  startTime: string;
  endTime: string;
  daysMask: number;
  active: boolean;
}

export interface BranchUtilization {
  branchId: string;
  totalChairs: number;
  activeChairs: number;
  occupiedChairs: number;
  utilizationPercent: number;
  chairs: ChairDto[];
}

export interface ExpenseItem {
  id: string;
  branchId?: string;
  category: string;
  description?: string;
  amountEtb: number;
  expenseDate: string;
  taxDeductible: boolean;
  receiptUrl?: string;
}

export interface TaxFiling {
  id: string;
  periodStart: string;
  periodEnd: string;
  taxableRevenueEtb: number;
  taxCollectedEtb: number;
  deductibleExpensesEtb: number;
  taxDueEtb: number;
  /** DRAFT or FILED — FILED is internal bookkeeping only. */
  status: string;
  filedAt?: string;
  notes?: string;
  /** Always false until a government tax API exists. */
  externalFilingSupported?: boolean;
  externalFilingNote?: string;
}

export interface FinanceModuleScope {
  summary: string;
  inScope: string[];
  outOfScope: string[];
  externalTaxFilingSupported: boolean;
  externalTaxFilingNote: string;
}

export interface SupportSession {
  token: string;
  sessionId: string;
  targetUserId: string;
  targetEmail: string;
  targetRole: string;
  organizationId: string;
  impersonatorUserId: string;
  impersonatorEmail: string;
  expiresInMinutes: number;
}

export interface PlatformStaffUser {
  id: string;
  email: string;
  role: string;
  active: boolean;
}

export interface AuditLogEntry {
  id: string;
  userEmail: string;
  action: string;
  entityName: string;
  entityId?: string;
  oldValues?: string;
  newValues?: string;
  createdAt?: string;
}

export interface AdminService {
  id: string;
  branchId: string;
  name: string;
  description?: string;
  durationMinutes: number;
  priceEtb: number;
}

export interface AdminBarber {
  id: string;
  branchId: string;
  fullName: string;
  phone?: string;
  rating?: number;
  compensationType?: string;
  commissionRate?: number;
  monthlySalary?: number;
  chairRentWeekly?: number;
  available?: boolean;
}

export interface BarberSchedule {
  id?: string;
  dayOfWeek: number;
  dayLabel?: string;
  startTime: string;
  endTime: string;
  active: boolean;
}

export interface AppointmentSummary {
  id: string;
  customerId: string;
  customerName: string;
  customerPhone?: string;
  serviceName: string;
  durationMinutes: number;
  servicePriceEtb: number;
  startTime?: string;
  endTime?: string;
  status: string;
  notes?: string;
  barberId?: string;
  barberName?: string;
}

export interface QueueEntry {
  id: string;
  customerName: string;
  customerPhone?: string;
  queueNumber: number;
  status: string;
  estimatedWaitMinutes?: number;
}

export interface PosOrder {
  id: string;
  status?: string;
  totalEtb?: number;
  paymentMethod?: string;
}

export interface CashDrawerStatus {
  id: string;
  branchId: string;
  status: string;
  openingBalanceEtb: number;
  cashSalesEtb: number;
  cashInEtb: number;
  cashOutEtb: number;
  cashRefundsEtb: number;
  expectedCashEtb: number;
  actualCashEtb?: number | null;
  varianceEtb?: number | null;
  closeNotes?: string | null;
  openedByUserId?: string | null;
  openedByName?: string | null;
  openedAt?: string | null;
  closedByUserId?: string | null;
  closedByName?: string | null;
  closedAt?: string | null;
}
