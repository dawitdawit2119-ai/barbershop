import { request } from './http';
import { API_URL } from './config';
import { saveSession } from './auth';
import type { AuthSession } from './types';

export interface BookingBranch {
  id: string;
  name: string;
  area: string;
  locationCity: string;
  chairsCount: number;
}

export interface BookingService {
  id: string;
  name: string;
  description: string;
  durationMinutes: number;
  priceEtb: number;
}

export interface BookingBarber {
  id: string;
  fullName: string;
  rating: number;
  totalReviews: number;
  available: boolean;
}

export interface BranchCatalog {
  branchId: string;
  branchName: string;
  area: string;
  services: BookingService[];
  barbers: BookingBarber[];
}

export interface FastestSlot {
  barberId: string;
  barberName: string;
  barberRating: number;
  startTime: string;
  durationMinutes: number;
  priceEtb: number;
}

export interface BookingConfirmation {
  appointmentId: string;
  branchId: string;
  branchName: string;
  barberId: string;
  barberName: string;
  customerId: string;
  customerName: string;
  serviceId: string;
  serviceName: string;
  startTime: string;
  endTime: string;
  status: string;
  priceEtb: number;
}

export const bookingApi = {
  branches: () => request<BookingBranch[]>('/booking/branches'),

  catalog: (branchId: string) => request<BranchCatalog>(`/booking/catalog/${branchId}`),

  slots: (barberId: string, serviceId: string, date: string) =>
    request<string[]>(
      `/booking/slots?barberId=${barberId}&serviceId=${serviceId}&date=${encodeURIComponent(date)}`,
    ),

  fastest: async (branchId: string, serviceId: string, date: string) => {
    try {
      return await request<FastestSlot>(
        `/booking/fastest?branchId=${branchId}&serviceId=${serviceId}&date=${encodeURIComponent(date)}`,
      );
    } catch {
      return null;
    }
  },

  create: (body: {
    branchId: string;
    barberId: string;
    customerId?: string;
    serviceId: string;
    startTime: string;
  }) => request<BookingConfirmation>('/booking', { method: 'POST', body: JSON.stringify(body) }),

  loginCustomer: async (email: string, password: string) => {
    const res = await fetch(`${API_URL}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password }),
    });
    if (!res.ok) {
      if (res.status === 401) throw new Error('Invalid email or password');
      throw new Error(`Login failed (${res.status}). Check API URL: ${API_URL}`);
    }
    const session = (await res.json()) as AuthSession;
    saveSession(session);
    return session;
  },

  registerCustomer: async (body: {
    fullName: string;
    phone: string;
    email: string;
    password: string;
  }) => {
    const res = await fetch(`${API_URL}/auth/register/customer`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    if (!res.ok) {
      const text = await res.text();
      throw new Error(text || 'Registration failed');
    }
    const session = (await res.json()) as AuthSession;
    saveSession(session);
    return session;
  },
};
