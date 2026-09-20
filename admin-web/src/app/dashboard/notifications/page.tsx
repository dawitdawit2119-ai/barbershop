'use client';

import { useState } from 'react';
import { Bell, MessageCircle, Send } from 'lucide-react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { Modal } from '@/components/ui/Modal';
import { PermissionGate } from '@/components/PermissionGate';
import { Textarea } from '@/components/ui/Textarea';
import { useFetch } from '@/hooks/useFetch';

export default function NotificationsPage() {
  const { data, loading, reload } = useFetch(() => api.notificationLogs(), []);
  const logs = data ?? [];
  const [composeOpen, setComposeOpen] = useState(false);
  const [phone, setPhone] = useState('');
  const [message, setMessage] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function sendMessage() {
    if (!phone.trim() || !message.trim()) {
      setError('Phone and message are required');
      return;
    }
    setBusy(true);
    setError(null);
    try {
      await api.sendNotification({
        phone: phone.trim(),
        message: message.trim(),
        channel: 'SMS',
        messageType: 'STAFF_MESSAGE',
      });
      setComposeOpen(false);
      setPhone('');
      setMessage('');
      reload();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Send failed');
    } finally {
      setBusy(false);
    }
  }

  if (loading) return <LoadingGrid cards={2} variant="bento" />;

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Bell}
        title="Notifications"
        subtitle="Compose staff messages and review dispatch history"
        badge={<Badge variant="info">{logs.length} logged</Badge>}
        action={
          <PermissionGate permission="notifications.send">
            <button type="button" className="btn-primary" onClick={() => setComposeOpen(true)}>
              <Send size={16} />
              Send message
            </button>
          </PermissionGate>
        }
      />

      {error && !composeOpen && (
        <div className="mb-4 rounded-2xl border border-rose-200 bg-rose-50 px-4 py-3 text-sm text-rose-700">
          {error}
        </div>
      )}

      {logs.length === 0 ? (
        <EmptyState
          icon={MessageCircle}
          title="No notifications yet"
          description="Booking reminders and staff messages will appear here."
        />
      ) : (
        <div className="mx-auto max-w-2xl space-y-4">
          {logs.map((l) => (
            <div key={l.id} className="card animate-slide-up !p-4">
              <div className="mb-3 flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <div className="flex h-8 w-8 items-center justify-center rounded-full bg-emerald-50 text-emerald-700 ring-1 ring-emerald-200">
                    <MessageCircle size={16} />
                  </div>
                  <div>
                    <p className="text-sm font-semibold text-brand-dark">{l.messageType}</p>
                    <p className="text-xs text-gray-500">{l.recipientPhone}</p>
                  </div>
                </div>
                <div className="text-right">
                  <Badge variant={l.status === 'SENT' || l.status === 'DELIVERED' ? 'success' : 'neutral'}>
                    {l.status}
                  </Badge>
                  {l.sentAt && (
                    <p className="mt-1 text-[10px] text-gray-500">{new Date(l.sentAt).toLocaleString()}</p>
                  )}
                </div>
              </div>
              <div className="chat-bubble">{l.payload}</div>
            </div>
          ))}
        </div>
      )}

      <Modal open={composeOpen} onClose={() => setComposeOpen(false)} title="Send notification">
        <div className="space-y-4">
          {error && (
            <div className="rounded-2xl border border-rose-200 bg-rose-50 px-3 py-2 text-sm text-rose-700">
              {error}
            </div>
          )}
          <FormField label="Phone">
            <Input
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              placeholder="+2519..."
              inputMode="tel"
            />
          </FormField>
          <FormField label="Message">
            <Textarea
              value={message}
              onChange={(e) => setMessage(e.target.value)}
              placeholder="Your appointment is ready…"
            />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={sendMessage}>
            Send
          </button>
        </div>
      </Modal>
    </div>
  );
}
