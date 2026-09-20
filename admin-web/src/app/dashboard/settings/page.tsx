'use client';

import { Settings } from 'lucide-react';
import { useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { useFetch } from '@/hooks/useFetch';

const LABELS: Record<string, string> = {
  tax_rate_percent: 'Tax rate (%)',
  booking_buffer_minutes: 'Booking buffer (minutes)',
  review_auto_approve: 'Auto-approve reviews (true/false)',
  review_edit_window_hours: 'Customer review edit window (hours, 0 = no edits)',
  review_submit_window_days: 'Days after visit to allow a review (0 = unlimited)',
  cancellation_notice_hours: 'Cancellation notice (hours)',
  loyalty_points_per_etb: 'Loyalty points per ETB',
  booking_deposit_percent: 'Booking deposit (%)',
  marketing_enabled: 'Marketing automation enabled (true/false)',
  marketing_rebooking_days: 'Default rebooking days threshold',
  pricing_weekend_surcharge_etb: 'Weekend surcharge (ETB)',
  pricing_vip_surcharge_etb: 'VIP barber surcharge (ETB)',
  pricing_offpeak_discount_etb: 'Off-peak discount (ETB)',
};

export default function SettingsPage() {
  const { data, loading, reload } = useFetch(() => api.orgSettings(), []);
  const [draft, setDraft] = useState<Record<string, string>>({});
  const [saving, setSaving] = useState(false);

  if (loading || !data) return <LoadingGrid cards={2} variant="bento" />;

  const values = { ...data.values, ...draft };

  async function save() {
    setSaving(true);
    try {
      await api.updateSettings(draft);
      setDraft({});
      reload();
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="animate-fade-in">
      <PageHeader icon={Settings} title="Organization Settings" subtitle="Runtime shop configuration" />

      <div className="card max-w-2xl space-y-4">
        {Object.entries(LABELS).map(([key, label]) => (
          <label key={key} className="block">
            <span className="label-caps">{label}</span>
            <input
              className="mt-2 w-full rounded-xl border border-gray-200 px-4 py-2"
              value={values[key] ?? ''}
              onChange={(e) => setDraft((prev) => ({ ...prev, [key]: e.target.value }))}
            />
          </label>
        ))}
        <button type="button" className="btn-primary" disabled={saving || Object.keys(draft).length === 0} onClick={save}>
          {saving ? 'Saving…' : 'Save settings'}
        </button>
      </div>
    </div>
  );
}
