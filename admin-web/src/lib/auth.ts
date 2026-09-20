'use client';

import type { AuthSession, SupportSession } from './types';

const TOKEN_KEY = 'admin_token';
const REFRESH_KEY = 'admin_refresh';
const SESSION_KEY = 'admin_session';
/** Single support-session record: backup platform session + active meta. */
const SUPPORT_STATE_KEY = 'admin_support_state';

export interface SupportState {
  backup: AuthSession;
  meta: {
    sessionId: string;
    impersonatorUserId: string;
    impersonatorEmail: string;
    targetUserId: string;
    targetEmail: string;
    targetRole: string;
    organizationId: string;
    expiresInMinutes: number;
    startedAt: string;
  };
}

export type SupportMeta = SupportState['meta'];

export function saveSession(session: AuthSession) {
  localStorage.setItem(TOKEN_KEY, session.token);
  if (session.refreshToken) localStorage.setItem(REFRESH_KEY, session.refreshToken);
  else localStorage.removeItem(REFRESH_KEY);
  localStorage.setItem(SESSION_KEY, JSON.stringify(session));
}

export function getToken(): string | null {
  if (typeof window === 'undefined') return null;
  return localStorage.getItem(TOKEN_KEY);
}

export function getRefreshToken(): string | null {
  if (typeof window === 'undefined') return null;
  return localStorage.getItem(REFRESH_KEY);
}

export function getSession(): AuthSession | null {
  if (typeof window === 'undefined') return null;
  const raw = localStorage.getItem(SESSION_KEY);
  return raw ? (JSON.parse(raw) as AuthSession) : null;
}

function readSupportState(): SupportState | null {
  if (typeof window === 'undefined') return null;
  const raw = localStorage.getItem(SUPPORT_STATE_KEY);
  return raw ? (JSON.parse(raw) as SupportState) : null;
}

export function getSupportMeta(): SupportMeta | null {
  return readSupportState()?.meta ?? null;
}

export function isSupportSession(): boolean {
  return Boolean(getSession()?.supportSession || readSupportState());
}

/** Switch into a tenant user while preserving the super-admin session for exit. */
export function enterSupportSession(support: SupportSession): AuthSession {
  const current = getSession();
  if (!current) throw new Error('No active platform session to preserve');
  if (isSupportSession()) throw new Error('Already in a support session');

  const state: SupportState = {
    backup: current,
    meta: {
      sessionId: support.sessionId,
      impersonatorUserId: support.impersonatorUserId,
      impersonatorEmail: support.impersonatorEmail,
      targetUserId: support.targetUserId,
      targetEmail: support.targetEmail,
      targetRole: support.targetRole,
      organizationId: support.organizationId,
      expiresInMinutes: support.expiresInMinutes,
      startedAt: new Date().toISOString(),
    },
  };
  localStorage.setItem(SUPPORT_STATE_KEY, JSON.stringify(state));

  const tenantSession: AuthSession = {
    token: support.token,
    userId: support.targetUserId,
    email: support.targetEmail,
    role: support.targetRole,
    organizationId: support.organizationId,
    supportSession: true,
    impersonatorEmail: support.impersonatorEmail,
    supportSessionId: support.sessionId,
  };
  localStorage.removeItem(REFRESH_KEY);
  saveSession(tenantSession);
  return tenantSession;
}

/** Restore the preserved super-admin session and leave the tenant workspace. */
export function exitSupportSession(): AuthSession | null {
  const state = readSupportState();
  localStorage.removeItem(SUPPORT_STATE_KEY);
  // Legacy keys from earlier support UX
  localStorage.removeItem('admin_support_backup');
  localStorage.removeItem('admin_support_meta');
  localStorage.removeItem('support_impersonation_token');

  if (!state?.backup) {
    clearSession();
    return null;
  }

  saveSession(state.backup);
  return state.backup;
}

export function clearSession() {
  localStorage.removeItem(TOKEN_KEY);
  localStorage.removeItem(REFRESH_KEY);
  localStorage.removeItem(SESSION_KEY);
  localStorage.removeItem(SUPPORT_STATE_KEY);
  localStorage.removeItem('admin_support_backup');
  localStorage.removeItem('admin_support_meta');
  localStorage.removeItem('support_impersonation_token');
}
