import type { AuthSession } from './types';

const KEY = 'barber_session';

export function saveSession(session: AuthSession) {
  localStorage.setItem(KEY, JSON.stringify(session));
}

export function getSession(): AuthSession | null {
  const raw = localStorage.getItem(KEY);
  return raw ? (JSON.parse(raw) as AuthSession) : null;
}

export function clearSession() {
  localStorage.removeItem(KEY);
}

export function getToken(): string | null {
  return getSession()?.token ?? null;
}
