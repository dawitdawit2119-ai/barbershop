'use client';

import { TrendingUp } from 'lucide-react';
import { useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { useFetch } from '@/hooks/useFetch';

const DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const HOURS = Array.from({ length: 13 }, (_, i) => i + 8);

export default function DemandPage() {
  const [lookback, setLookback] = useState(28);
  const { data, loading, reload } = useFetch(() => api.demandForecast(lookback), [lookback]);

  if (loading || !data) return <LoadingGrid cards={3} variant="bento" />;

  const cellMap = new Map(data.heatmap.map((c) => [`${c.dayOfWeek}-${c.hour}`, c]));

  return (
    <div className="animate-fade-in space-y-6">
      <PageHeader
        icon={TrendingUp}
        title="Demand forecast"
        subtitle={`Historical occupancy heatmap · last ${lookback} days · ${data.totalBookings} bookings`}
        action={
          <div className="flex gap-2">
            <select
              className="rounded-xl border border-gray-200 px-3 py-2 text-sm"
              value={lookback}
              onChange={(e) => setLookback(Number(e.target.value))}
            >
              <option value={14}>14 days</option>
              <option value={28}>28 days</option>
              <option value={60}>60 days</option>
            </select>
            <button type="button" className="btn-secondary" onClick={() => reload()}>
              Refresh
            </button>
          </div>
        }
      />

      <div className="card overflow-x-auto">
        <h2 className="mb-4 font-display text-lg font-bold">Weekly heatmap</h2>
        <table className="w-full min-w-[720px] border-collapse text-center text-xs">
          <thead>
            <tr>
              <th className="p-2 text-left text-gray-500">Day</th>
              {HOURS.map((h) => (
                <th key={h} className="p-2 text-gray-500">{h}:00</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {DAYS.map((label, dow) => (
              <tr key={label}>
                <td className="p-2 text-left font-medium text-gray-700">{label.slice(0, 3)}</td>
                {HOURS.map((hour) => {
                  const cell = cellMap.get(`${dow}-${hour}`);
                  const intensity = cell?.intensity ?? 0;
                  const bookings = cell?.bookings ?? 0;
                  const bg = intensity === 0
                    ? 'bg-gray-50'
                    : intensity < 0.35
                      ? 'bg-emerald-100'
                      : intensity < 0.7
                        ? 'bg-amber-200'
                        : 'bg-rose-300';
                  return (
                    <td key={hour} className={`p-1`}>
                      <div
                        className={`rounded-md px-1 py-2 ${bg}`}
                        title={`${label} ${hour}:00 — ${bookings} bookings`}
                      >
                        {bookings || '·'}
                      </div>
                    </td>
                  );
                })}
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <div className="grid gap-6 lg:grid-cols-2">
        <div className="card">
          <h2 className="mb-3 font-display text-lg font-bold">Peak windows</h2>
          <ul className="space-y-2 text-sm">
            {data.peakWindows.map((p) => (
              <li key={`${p.dayOfWeek}-${p.hour}`} className="flex justify-between border-b border-gray-100 py-2">
                <span>
                  {p.dayLabel} {p.hour}:00
                  <span className="ml-2 text-xs text-gray-500">{p.recommendation}</span>
                </span>
                <span className="font-semibold">{p.bookings}</span>
              </li>
            ))}
            {data.peakWindows.length === 0 && <li className="text-gray-500">Not enough history yet.</li>}
          </ul>
        </div>
        <div className="card">
          <h2 className="mb-3 font-display text-lg font-bold">Quiet windows</h2>
          <ul className="space-y-2 text-sm">
            {data.quietWindows.map((p) => (
              <li key={`${p.dayOfWeek}-${p.hour}-q`} className="flex justify-between border-b border-gray-100 py-2">
                <span>
                  {p.dayLabel} {p.hour}:00
                  <span className="ml-2 text-xs text-gray-500">{p.recommendation}</span>
                </span>
                <span className="font-semibold">{p.bookings}</span>
              </li>
            ))}
          </ul>
        </div>
      </div>
    </div>
  );
}
