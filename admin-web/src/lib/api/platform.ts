import { request } from '../http';
import type {
  AuditLogEntry,
  PlatformStaffUser,
  PlatformTenant,
  PlatformTenantDetail,
  SupportSession,
} from '../types';

export const platformApi = {
  platformTenants: () => request<PlatformTenant[]>('/platform/tenants'),
  platformTenant: (organizationId: string) => request<PlatformTenantDetail>(`/platform/tenants/${organizationId}`),
  createPlatformTenant: (body: {
    organizationName: string;
    branchName: string;
    area: string;
    ownerEmail: string;
    ownerPassword: string;
    planId?: string;
  }) =>
    request<PlatformTenantDetail>('/platform/tenants', {
      method: 'POST',
      body: JSON.stringify(body),
    }),
  updatePlatformTenantSubscription: (
    organizationId: string,
    body: { planId?: string; status?: string; extendTrialDays?: number },
  ) =>
    request<PlatformTenantDetail>(`/platform/tenants/${organizationId}/subscription`, {
      method: 'PATCH',
      body: JSON.stringify(body),
    }),
  platformAudit: () => request<AuditLogEntry[]>('/platform/audit'),
  platformTenantUsers: (organizationId: string) =>
    request<PlatformStaffUser[]>(`/platform/tenants/${organizationId}/users`),
  impersonateTenantUser: (organizationId: string, body: { targetUserId?: string; targetEmail?: string }) =>
    request<SupportSession>(`/platform/tenants/${organizationId}/impersonate`, {
      method: 'POST',
      body: JSON.stringify(body),
    }),
};
