import { API_URL, DEMO } from './config';
import { cacheAppointments, enqueueSync, getCachedAppointments, getCachedNext } from './db';
import { clearSession, getToken, saveSession } from './auth';
import type { AppointmentSummary, AuthSession, LiveShopStatus } from './types';

async function request<T>(path: string, init: RequestInit = {}): Promise<T> {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    ...(init.headers as Record<string, string>),
  };
  const token = getToken();
  if (token) headers.Authorization = `Bearer ${token}`;

  const res = await fetch(`${API_URL}${path}`, { ...init, headers });
  if (!res.ok) throw new Error(`API ${res.status}`);
  if (res.status === 204) return undefined as T;
  return res.json() as Promise<T>;
}

async function queueOfflineOperation(
  operationType: string,
  payload: Record<string, any>,
  queueLabel: string,
) {
  await enqueueSync({
    operationId: crypto.randomUUID(),
    deviceId: 'barber-pwa-1',
    timestamp: new Date().toISOString(),
    operationType,
    payload,
    createdAt: new Date().toISOString(),
    label: queueLabel,
  });
  return { queued: true };
}

export async function login(email: string, password: string): Promise<AuthSession> {
  const res = await fetch(`${API_URL}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  if (!res.ok) throw new Error('Login failed');
  const session = (await res.json()) as AuthSession;
  saveSession(session);
  return session;
}

export function logout() {
  clearSession();
}

export async function fetchAndCacheBarberData(barberId: string) {
  try {
    const [nextRes, todayRes] = await Promise.all([
      fetch(`${API_URL}/appointments/barber/${barberId}/next`, {
        headers: { Authorization: `Bearer ${getToken()}` },
      }),
      fetch(`${API_URL}/appointments/barber/${barberId}/today`, {
        headers: { Authorization: `Bearer ${getToken()}` },
      }),
    ]);

    const next = nextRes.status === 200 ? ((await nextRes.json()) as AppointmentSummary) : null;
    const today = todayRes.ok ? ((await todayRes.json()) as AppointmentSummary[]) : [];
    await cacheAppointments(barberId, today, next);
    return { next, today, fromCache: false };
  } catch {
    const next = await getCachedNext(barberId);
    const today = await getCachedAppointments();
    return { next, today, fromCache: true };
  }
}

export async function getLiveShop(branchId: string): Promise<LiveShopStatus | null> {
  try {
    return await request<LiveShopStatus>(`/liveshop/${branchId}`);
  } catch {
    return null;
  }
}

export async function updateStatus(appointmentId: string, status: string) {
  if (!navigator.onLine) {
    return queueOfflineOperation('UPDATE_STATUS', { appointmentId, status }, `Mark ${status}`);
  }
  try {
    const data = await request(`/appointments/${appointmentId}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ status }),
    });
    return { queued: false, data };
  } catch (err) {
    return queueOfflineOperation('UPDATE_STATUS', { appointmentId, status }, `Mark ${status}`);
  }
}

export async function completeAppointment(
  appointmentId: string,
  paymentMethod: string,
  tip = 0,
  loyaltyPointsToRedeem = 0,
) {
  const payload = { appointmentId, paymentMethod, tip, loyaltyPointsToRedeem };
  if (!navigator.onLine) {
    return queueOfflineOperation('COMPLETE_SERVICE', payload, 'Checkout & complete');
  }
  try {
    const data = await request(`/appointments/${appointmentId}/complete`, {
      method: 'POST',
      body: JSON.stringify(payload),
    });
    return { queued: false, data };
  } catch (err) {
    return queueOfflineOperation('COMPLETE_SERVICE', payload, 'Checkout & complete');
  }
}

export const BARBER_ID = DEMO.dawitBarberId;
export const BRANCH_ID = DEMO.boleBranchId;
