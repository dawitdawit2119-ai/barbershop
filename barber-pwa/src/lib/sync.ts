import { getSyncQueue, removeSyncItem } from './db';
import { API_URL } from './config';
import { getToken } from './auth';

export async function processSyncQueue(): Promise<{ synced: number; failed: number }> {
  if (!navigator.onLine) return { synced: 0, failed: 0 };

  const queue = await getSyncQueue();
  if (queue.isEmpty || queue.length === 0) return { synced: 0, failed: 0 };

  let synced = 0;
  let failed = 0;

  const batchPayload = queue.map((item) => ({
    operationId: item.operationId,
    deviceId: item.deviceId || 'barber-pwa-1',
    userId: item.userId,
    timestamp: item.timestamp || new Date().toISOString(),
    operationType: item.operationType,
    payload: item.payload,
  }));

  try {
    const res = await fetch(`${API_URL}/offline/operations/batch`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${getToken()}`,
      },
      body: JSON.stringify(batchPayload),
    });

    if (res.ok) {
      const results = (await res.json()) as Array<{
        operationId: string;
        status: string;
        replayed: boolean;
      }>;

      for (let i = 0; i < queue.length; i++) {
        const item = queue[i];
        const r = results[i];
        if (r && (r.status === 'APPLIED' || r.replayed)) {
          if (item.id != null) {
            await removeSyncItem(item.id);
          }
          synced++;
        } else {
          failed++;
        }
      }
    } else {
      failed += queue.length;
    }
  } catch {
    failed += queue.length;
  }

  return { synced, failed };
}
