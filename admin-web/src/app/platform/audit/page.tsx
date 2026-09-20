'use client';

import { ScrollText } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import type { AuditLogEntry } from '@/lib/types';

function formatDate(value?: string) {
  if (!value) return '—';
  return new Date(value).toLocaleString();
}

export default function PlatformAuditPage() {
  const [logs, setLogs] = useState<AuditLogEntry[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      setLogs(await api.platformAudit());
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load audit log');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={ScrollText}
        title="Platform audit log"
        subtitle="Cross-tenant actions performed by super admins"
        action={
          <button type="button" className="btn-secondary" onClick={load} disabled={loading}>
            Refresh
          </button>
        }
      />

      {error && (
        <div className="mb-4 rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700">{error}</div>
      )}

      <div className="card overflow-x-auto">
        {loading ? (
          <p className="text-sm text-gray-500">Loading audit log…</p>
        ) : logs.length === 0 ? (
          <p className="text-sm text-gray-500">No platform actions recorded yet.</p>
        ) : (
          <table className="w-full min-w-[720px] text-left text-sm">
            <thead>
              <tr className="border-b text-gray-500">
                <th className="py-3 pr-4">When</th>
                <th className="py-3 pr-4">Action</th>
                <th className="py-3 pr-4">Entity</th>
                <th className="py-3 pr-4">By</th>
                <th className="py-3">Details</th>
              </tr>
            </thead>
            <tbody>
              {logs.map((entry) => (
                <tr key={entry.id} className="border-b border-gray-100 align-top">
                  <td className="py-3 pr-4 whitespace-nowrap">{formatDate(entry.createdAt)}</td>
                  <td className="py-3 pr-4">{entry.action}</td>
                  <td className="py-3 pr-4">
                    {entry.entityName}
                    {entry.entityId && (
                      <p className="text-xs text-gray-400">{entry.entityId.slice(0, 8)}…</p>
                    )}
                  </td>
                  <td className="py-3 pr-4">{entry.userEmail}</td>
                  <td className="py-3 text-xs text-gray-600">
                    {entry.oldValues && <p className="line-through opacity-70">{entry.oldValues}</p>}
                    {entry.newValues && <p>{entry.newValues}</p>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  );
}
