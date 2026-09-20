import { openDB, type DBSchema, type IDBPDatabase } from 'idb';
import type { AppointmentSummary, SyncQueueItem } from './types';

interface BarberDB extends DBSchema {
  appointments: {
    key: string;
    value: AppointmentSummary;
  };
  nextAppointment: {
    key: string;
    value: AppointmentSummary | null;
  };
  syncQueue: {
    key: number;
    value: SyncQueueItem;
    indexes: { 'by-created': string };
  };
  meta: {
    key: string;
    value: { updatedAt: string; barberId: string };
  };
}

let dbPromise: Promise<IDBPDatabase<BarberDB>> | null = null;

export function getDb() {
  if (!dbPromise) {
    dbPromise = openDB<BarberDB>('barber-pwa', 1, {
      upgrade(db) {
        db.createObjectStore('appointments', { keyPath: 'id' });
        db.createObjectStore('nextAppointment');
        const queue = db.createObjectStore('syncQueue', { keyPath: 'id', autoIncrement: true });
        queue.createIndex('by-created', 'createdAt');
        db.createObjectStore('meta');
      },
    });
  }
  return dbPromise;
}

export async function cacheAppointments(barberId: string, list: AppointmentSummary[], next: AppointmentSummary | null) {
  const db = await getDb();
  const tx = db.transaction(['appointments', 'nextAppointment', 'meta'], 'readwrite');
  await tx.objectStore('appointments').clear();
  for (const a of list) await tx.objectStore('appointments').put(a);
  await tx.objectStore('nextAppointment').put(next, barberId);
  await tx.objectStore('meta').put({ updatedAt: new Date().toISOString(), barberId }, 'lastSync');
  await tx.done;
}

export async function getCachedNext(barberId: string): Promise<AppointmentSummary | null> {
  const db = await getDb();
  return (await db.get('nextAppointment', barberId)) ?? null;
}

export async function getCachedAppointments(): Promise<AppointmentSummary[]> {
  const db = await getDb();
  return db.getAll('appointments');
}

export async function enqueueSync(item: Omit<SyncQueueItem, 'id'>) {
  const db = await getDb();
  await db.add('syncQueue', item as SyncQueueItem);
}

export async function getSyncQueue(): Promise<SyncQueueItem[]> {
  const db = await getDb();
  return db.getAllFromIndex('syncQueue', 'by-created');
}

export async function removeSyncItem(id: number) {
  const db = await getDb();
  await db.delete('syncQueue', id);
}

export async function getLastSync(): Promise<string | null> {
  const db = await getDb();
  const meta = await db.get('meta', 'lastSync');
  return meta?.updatedAt ?? null;
}
