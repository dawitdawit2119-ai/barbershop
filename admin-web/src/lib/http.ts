import { API_URL } from './config';
import { clearSession, getRefreshToken, getToken, isSupportSession, saveSession } from './auth';
import type { AuthSession } from './types';

async function refreshIfNeeded(res: Response): Promise<boolean> {
  if (res.status !== 401) return false;
  if (isSupportSession()) return false;
  const refresh = getRefreshToken();
  if (!refresh) return false;

  const refreshRes = await fetch(`${API_URL}/auth/refresh`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ refreshToken: refresh }),
  });

  if (!refreshRes.ok) {
    clearSession();
    return false;
  }

  const session = (await refreshRes.json()) as AuthSession;
  saveSession(session);
  return true;
}

/** Shared authenticated fetch with optional 401 refresh (skipped during support sessions). */
export async function request<T>(path: string, init: RequestInit = {}): Promise<T> {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    ...(init.headers as Record<string, string>),
  };
  const token = getToken();
  if (token) headers.Authorization = `Bearer ${token}`;

  let res = await fetch(`${API_URL}${path}`, { ...init, headers });

  if (res.status === 401 && (await refreshIfNeeded(res))) {
    headers.Authorization = `Bearer ${getToken()}`;
    res = await fetch(`${API_URL}${path}`, { ...init, headers });
  }

  if (!res.ok) {
    const text = await res.text();
    throw new Error(text || `Request failed: ${res.status}`);
  }

  if (res.status === 204) return undefined as T;
  return res.json() as Promise<T>;
}

export async function login(email: string, password: string): Promise<AuthSession> {
  let res: Response;
  try {
    res = await fetch(`${API_URL}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password }),
    });
  } catch {
    throw new Error(`Cannot reach API at ${API_URL}. Is the backend on port 8090?`);
  }

  if (!res.ok) {
    if (res.status === 401) throw new Error('Invalid email or password');
    if (res.status === 429) throw new Error('Too many login attempts. Wait a minute and try again.');
    throw new Error(`Login failed (${res.status}). Check API URL: ${API_URL}`);
  }

  const session = (await res.json()) as AuthSession;
  saveSession(session);
  return session;
}

export async function logout() {
  try {
    await request('/auth/logout', { method: 'POST' });
  } finally {
    clearSession();
  }
}
