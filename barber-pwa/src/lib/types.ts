export interface AuthSession {
  token: string;
  refreshToken?: string;
  email: string;
  role: string;
  branchId?: string;
}

export interface AppointmentSummary {
  id: string;
  customerName: string;
  serviceName: string;
  servicePriceEtb: number;
  durationMinutes: number;
  status: string;
  notes?: string;
  startTime?: string;
}

export interface LiveShopStatus {
  branchName: string;
  activeChairs: number;
  totalChairs: number;
  todayRevenueEtb: number;
  waitingCount?: number;
}

export interface SyncQueueItem {
  id?: number;
  operationId: string;
  deviceId: string;
  userId?: string;
  timestamp: string;
  operationType: string;
  payload: Record<string, any>;
  createdAt: string;
  label: string;
}
