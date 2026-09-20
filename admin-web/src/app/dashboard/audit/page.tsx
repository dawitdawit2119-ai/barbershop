'use client';

import { ClipboardList } from 'lucide-react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { useFetch } from '@/hooks/useFetch';

export default function AuditPage() {
  const { data, loading } = useFetch(() => api.auditLogs(), []);

  if (loading) return <LoadingGrid cards={2} variant="bento" />;

  return (
    <div className="animate-fade-in">
      <PageHeader icon={ClipboardList} title="Audit Log" subtitle="Recent security and business changes" />

      <div className="space-y-3">
        {(data ?? []).map((entry) => (
          <div key={entry.id} className="card">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <p className="font-semibold text-gray-900">{entry.action}</p>
              <p className="text-xs text-gray-500">{entry.createdAt ?? '—'}</p>
            </div>
            <p className="mt-1 text-sm text-gray-600">
              {entry.entityName} {entry.entityId ? `#${entry.entityId}` : ''} · {entry.userEmail}
            </p>
            {entry.newValues && (
              <pre className="mt-2 overflow-x-auto rounded-lg bg-gray-50 p-3 text-xs text-gray-700">{entry.newValues}</pre>
            )}
          </div>
        ))}
      </div>
    </div>
  );
}
