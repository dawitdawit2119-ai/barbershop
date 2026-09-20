import { request } from '../http';
import type {
  AdminBarber,
  AdminService,
  AppointmentSummary,
  AuditLogEntry,
  BarberSchedule,
  CustomerProfile,
  ErpBranch,
  ErpContext,
  ErpRole,
  ErpUser,
  InventoryItem,
  LiveShopStatus,
  ManualPayment,
  NotificationLog,
  OrganizationOverview,
  PosOrder,
  CashDrawerStatus,
  PurchaseOrder,
  QueueEntry,
  ReviewSummary,
  SegmentSummary,
  SettingsSnapshot,
  StaffPayout,
  Supplier,
} from '../types';
import type { BranchCatalog, BookingConfirmation } from '../booking-api';

export const erpApi = {
  erpContext: () => request<ErpContext>('/admin/erp/context'),
  erpUsers: () => request<ErpUser[]>('/admin/erp/users'),
  createUser: (body: object) => request<ErpUser>('/admin/erp/users', { method: 'POST', body: JSON.stringify(body) }),
  inviteUser: (body: object) =>
    request<ErpUser>('/admin/erp/users/invite', { method: 'POST', body: JSON.stringify(body) }),
  resendInvite: (userId: string) =>
    request<ErpUser>(`/admin/erp/users/${userId}/invite`, { method: 'POST' }),
  updateUser: (id: string, body: object) =>
    request<ErpUser>(`/admin/erp/users/${id}`, { method: 'PUT', body: JSON.stringify(body) }),
  erpRoles: () => request<ErpRole[]>('/admin/erp/roles'),
  createRole: (body: object) => request<ErpRole>('/admin/erp/roles', { method: 'POST', body: JSON.stringify(body) }),
  updateRole: (id: string, body: object) =>
    request<ErpRole>(`/admin/erp/roles/${id}`, { method: 'PUT', body: JSON.stringify(body) }),
  deleteRole: (id: string) => request<void>(`/admin/erp/roles/${id}`, { method: 'DELETE' }),
  erpBranches: () => request<ErpBranch[]>('/admin/erp/branches'),
  createBranch: (body: object) => request<ErpBranch>('/admin/erp/branches', { method: 'POST', body: JSON.stringify(body) }),
  updateBranch: (id: string, body: object) =>
    request<ErpBranch>(`/admin/erp/branches/${id}`, { method: 'PUT', body: JSON.stringify(body) }),
  updateInventoryItem: (id: string, body: object) =>
    request(`/admin/erp/inventory/${id}`, { method: 'PATCH', body: JSON.stringify(body) }),
  createInventoryItem: (branchId: string, body: object) =>
    request<InventoryItem>(`/admin/erp/branches/${branchId}/inventory`, {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  overview: () => request<OrganizationOverview>('/branches/overview'),
  liveShop: (branchId: string) => request<LiveShopStatus>(`/liveshop/${branchId}`),
  updateQueueStatus: (queueId: string, status: string) =>
    request(`/queue/${queueId}/status`, { method: 'PATCH', body: JSON.stringify({ status }) }),
  pendingPayments: () => request<ManualPayment[]>('/payment/manual/pending'),
  verifyPayment: (submissionId: string, verifierUserId: string, approve: boolean) =>
    request(`/payment/manual/verify`, {
      method: 'POST',
      body: JSON.stringify({ submissionId, verifierUserId, approve, notes: approve ? 'Verified' : 'Rejected' }),
    }),
  inventory: (branchId: string) => request<InventoryItem[]>(`/inventory/branch/${branchId}`),
  staffPayout: (barberId: string, start: string, end: string) =>
    request<StaffPayout>(`/staff/${barberId}/payout?start=${start}&end=${end}`),
  notificationLogs: () => request<NotificationLog[]>('/notifications/logs'),
  sendNotification: (body: {
    phone?: string;
    customerId?: string;
    message: string;
    channel?: string;
    messageType?: string;
  }) => request<NotificationLog>('/notifications/send', { method: 'POST', body: JSON.stringify(body) }),
  bookingCatalog: (branchId: string) => request<BranchCatalog>(`/booking/catalog/${branchId}`),
  bookingSlots: (barberId: string, serviceId: string, date: string) =>
    request<string[]>(
      `/booking/slots?barberId=${barberId}&serviceId=${serviceId}&date=${encodeURIComponent(date)}`,
    ),
  createBooking: (body: {
    branchId: string;
    barberId: string;
    customerId?: string;
    serviceId: string;
    startTime: string;
    notes?: string;
  }) => request<BookingConfirmation>('/booking', { method: 'POST', body: JSON.stringify(body) }),
  lookupOrCreateCustomer: (body: { phone: string; fullName: string; preferredPayment?: string }) =>
    request<{ id: string; fullName: string; phone: string }>('/customers/lookup-or-create', {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  activeQueue: (branchId: string) => request<QueueEntry[]>(`/queue/active/${branchId}`),
  joinQueue: (body: {
    branchId: string;
    customerName: string;
    customerPhone: string;
    barberId?: string;
  }) => request<QueueEntry>('/queue/join', { method: 'POST', body: JSON.stringify(body) }),
  barberTodayAppointments: (barberId: string) =>
    request<AppointmentSummary[]>(`/appointments/barber/${barberId}/today`),
  updateAppointmentStatus: (appointmentId: string, status: string) =>
    request<AppointmentSummary>(`/appointments/${appointmentId}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ status }),
    }),
  rescheduleAppointment: (appointmentId: string, body: { startTime: string; barberId?: string }) =>
    request<AppointmentSummary>(`/appointments/${appointmentId}/reschedule`, {
      method: 'PATCH',
      body: JSON.stringify(body),
    }),
  completeAppointment: (
    appointmentId: string,
    body: {
      paymentMethod: string;
      tip?: number;
      discount?: number;
      loyaltyPointsToRedeem?: number;
      guardSides?: string;
      neckline?: string;
      beardNotes?: string;
      customNotes?: string;
    },
  ) =>
    request(`/appointments/${appointmentId}/complete`, {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  openCashDrawer: (body: { branchId: string; openingBalanceEtb: number }) =>
    request<CashDrawerStatus>('/pos/drawer/open', { method: 'POST', body: JSON.stringify(body) }),
  currentCashDrawer: (branchId: string) =>
    request<CashDrawerStatus | { open: false }>(`/pos/drawer/current?branchId=${branchId}`),
  closeCashDrawer: (body: {
    drawerId?: string;
    branchId?: string;
    actualCountEtb: number;
    notes?: string;
  }) => request<CashDrawerStatus>('/pos/drawer/close', { method: 'POST', body: JSON.stringify(body) }),
  cashDrawerIn: (drawerId: string, body: { amountEtb: number; reason?: string }) =>
    request<CashDrawerStatus>(`/pos/drawer/${drawerId}/cash-in`, {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  cashDrawerOut: (drawerId: string, body: { amountEtb: number; reason?: string }) =>
    request<CashDrawerStatus>(`/pos/drawer/${drawerId}/cash-out`, {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  refundPosOrder: (orderId: string, body?: { cashRefundEtb?: number; reason?: string }) =>
    request<PosOrder>(`/pos/orders/${orderId}/refund`, {
      method: 'POST',
      body: JSON.stringify(body ?? {}),
    }),
  posCheckout: (body: {
    branchId: string;
    customerId: string;
    barberId: string;
    subtotal: number;
    paymentMethod: string;
    discount?: number;
    items?: Array<{ inventoryItemId: string; quantity: number }>;
  }) => request<PosOrder>('/pos/checkout', { method: 'POST', body: JSON.stringify(body) }),
  suppliers: () => request<Supplier[]>('/inventory/procurement/suppliers'),
  createSupplier: (body: object) =>
    request<Supplier>('/inventory/procurement/suppliers', { method: 'POST', body: JSON.stringify(body) }),
  purchaseOrders: () => request<PurchaseOrder[]>('/inventory/procurement/orders'),
  createPO: (body: object) => request<PurchaseOrder>('/inventory/procurement/orders', { method: 'POST', body: JSON.stringify(body) }),
  createMultiLinePO: (body: {
    branchId: string;
    supplierId: string;
    lines: Array<{ inventoryItemId: string; quantity: number; unitCostEtb: number }>;
  }) => request<PurchaseOrder>('/inventory/procurement/orders', { method: 'POST', body: JSON.stringify(body) }),
  receivePO: (id: string) => request<PurchaseOrder>(`/inventory/procurement/orders/${id}/receive`, { method: 'POST' }),
  barberReviews: (barberId: string) => request<ReviewSummary[]>(`/reviews/barber/${barberId}`),
  branchReviews: (branchId: string) => request<ReviewSummary[]>(`/reviews/branch/${branchId}`),
  pendingReviews: (branchId: string) => request<ReviewSummary[]>(`/reviews/branch/${branchId}/pending`),
  moderateReview: (reviewId: string, status: 'APPROVED' | 'HIDDEN') =>
    request(`/reviews/${reviewId}/moderate`, { method: 'PATCH', body: JSON.stringify({ status }) }),
  respondReview: (reviewId: string, ownerResponse: string) =>
    request(`/reviews/${reviewId}/respond`, { method: 'PATCH', body: JSON.stringify({ ownerResponse }) }),
  crmCustomers: () => request<CustomerProfile[]>('/crm/customers'),
  crmCustomer: (id: string) => request<CustomerProfile>(`/crm/customers/${id}`),
  crmSegments: () => request<SegmentSummary[]>('/crm/segments'),
  crmSegmentCustomers: (segment: string) =>
    request<CustomerProfile[]>(`/crm/segments/${encodeURIComponent(segment)}/customers`),
  orgSettings: () => request<SettingsSnapshot>('/admin/settings'),
  updateSettings: (values: Record<string, string>) =>
    request<SettingsSnapshot>('/admin/settings', { method: 'PUT', body: JSON.stringify({ values }) }),
  adminServices: (branchId: string) => request<AdminService[]>(`/admin/branches/${branchId}/services`),
  createService: (branchId: string, body: object) =>
    request<AdminService>(`/admin/branches/${branchId}/services`, { method: 'POST', body: JSON.stringify(body) }),
  updateService: (serviceId: string, body: object) =>
    request<AdminService>(`/admin/services/${serviceId}`, { method: 'PUT', body: JSON.stringify(body) }),
  deleteService: (serviceId: string) => request<void>(`/admin/services/${serviceId}`, { method: 'DELETE' }),
  adminBarbers: (branchId: string) => request<AdminBarber[]>(`/admin/branches/${branchId}/barbers`),
  createBarber: (branchId: string, body: object) =>
    request<AdminBarber>(`/admin/branches/${branchId}/barbers`, { method: 'POST', body: JSON.stringify(body) }),
  updateBarber: (barberId: string, body: object) =>
    request<AdminBarber>(`/admin/barbers/${barberId}`, { method: 'PUT', body: JSON.stringify(body) }),
  getBarberSchedules: (barberId: string) =>
    request<BarberSchedule[]>(`/admin/barbers/${barberId}/schedules`),
  replaceBarberSchedules: (barberId: string, entries: object[]) =>
    request<BarberSchedule[]>(`/admin/barbers/${barberId}/schedules`, {
      method: 'PUT',
      body: JSON.stringify(entries),
    }),
  branchHolidays: (branchId: string) =>
    request<Array<{ id: string; holidayDate: string; name?: string }>>(
      `/admin/booking-availability/branches/${branchId}/holidays`,
    ),
  addBranchHoliday: (branchId: string, body: object) =>
    request(`/admin/booking-availability/branches/${branchId}/holidays`, {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  addBarberBreak: (barberId: string, body: object) =>
    request(`/admin/booking-availability/barbers/${barberId}/breaks`, {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  listBarberBreaks: (barberId: string) =>
    request<Array<{ id: string; dayOfWeek: number; startTime: string; endTime: string; label?: string }>>(
      `/admin/booking-availability/barbers/${barberId}/breaks`,
    ),
  deleteBarberBreak: (breakId: string) =>
    request<void>(`/admin/booking-availability/breaks/${breakId}`, { method: 'DELETE' }),
  addBarberTimeOff: (barberId: string, body: object) =>
    request(`/admin/booking-availability/barbers/${barberId}/time-off`, {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  listBarberTimeOff: (barberId: string) =>
    request<Array<{ id: string; startDate: string; endDate: string; reason?: string }>>(
      `/admin/booking-availability/barbers/${barberId}/time-off`,
    ),
  deleteBarberTimeOff: (timeOffId: string) =>
    request<void>(`/admin/booking-availability/time-off/${timeOffId}`, { method: 'DELETE' }),
  deleteBranchHoliday: (holidayId: string) =>
    request<void>(`/admin/booking-availability/holidays/${holidayId}`, { method: 'DELETE' }),
  authSessions: () => request<Array<{ id: string; deviceLabel?: string; expiresAt: string }>>('/auth/sessions'),
  revokeSession: (sessionId: string) => request<void>(`/auth/sessions/${sessionId}`, { method: 'DELETE' }),
  forgotPassword: (email: string) =>
    request<void>('/auth/forgot-password', { method: 'POST', body: JSON.stringify({ email }) }),
  ownerAiQuery: (prompt: string, branchId: string) =>
    request<{ answer: string; planner?: string; availableTools?: string[] }>('/ai/owner-query', {
      method: 'POST',
      body: JSON.stringify({ prompt, branchId }),
    }),
  aiTools: () =>
    request<Array<{ name: string; description: string; allowedRoles: string[] }>>('/ai/tools'),
  auditLogs: () => request<AuditLogEntry[]>('/audit/logs'),
};
