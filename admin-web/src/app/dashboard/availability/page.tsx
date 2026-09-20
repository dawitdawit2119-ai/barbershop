'use client';

import { CalendarDays, Coffee, Plane, Trash2 } from 'lucide-react';
import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import { useFetch } from '@/hooks/useFetch';

const DAYS = [
  { value: '1', label: 'Monday' },
  { value: '2', label: 'Tuesday' },
  { value: '3', label: 'Wednesday' },
  { value: '4', label: 'Thursday' },
  { value: '5', label: 'Friday' },
  { value: '6', label: 'Saturday' },
  { value: '7', label: 'Sunday' },
];

type BreakRow = { id: string; dayOfWeek: number; startTime: string; endTime: string; label?: string };
type TimeOffRow = { id: string; startDate: string; endDate: string; reason?: string };

export default function AvailabilityPage() {
  const { selectedBranchId, context } = useErp();
  const [holidayForm, setHolidayForm] = useState({ holidayDate: '', name: '' });
  const [breakForm, setBreakForm] = useState({ barberId: '', dayOfWeek: '1', startTime: '12:00', endTime: '13:00', label: 'Lunch' });
  const [timeOffForm, setTimeOffForm] = useState({ barberId: '', startDate: '', endDate: '', reason: '' });
  const [breaks, setBreaks] = useState<BreakRow[]>([]);
  const [timeOff, setTimeOff] = useState<TimeOffRow[]>([]);
  const [message, setMessage] = useState<string | null>(null);

  const branchName = context?.branches.find((b) => b.id === selectedBranchId)?.name ?? 'Branch';

  const { data: barbers } = useFetch(
    () => (selectedBranchId ? api.adminBarbers(selectedBranchId) : Promise.resolve([])),
    [selectedBranchId],
  );

  const { data: holidays, reload: reloadHolidays } = useFetch(
    () => (selectedBranchId ? api.branchHolidays(selectedBranchId) : Promise.resolve([])),
    [selectedBranchId],
  );

  async function reloadBreaks(barberId: string) {
    if (!barberId) {
      setBreaks([]);
      return;
    }
    setBreaks(await api.listBarberBreaks(barberId));
  }

  async function reloadTimeOff(barberId: string) {
    if (!barberId) {
      setTimeOff([]);
      return;
    }
    setTimeOff(await api.listBarberTimeOff(barberId));
  }

  useEffect(() => {
    if (breakForm.barberId) void reloadBreaks(breakForm.barberId);
  }, [breakForm.barberId]);

  useEffect(() => {
    if (timeOffForm.barberId) void reloadTimeOff(timeOffForm.barberId);
  }, [timeOffForm.barberId]);

  async function addHoliday() {
    if (!selectedBranchId || !holidayForm.holidayDate) return;
    await api.addBranchHoliday(selectedBranchId, holidayForm);
    setHolidayForm({ holidayDate: '', name: '' });
    setMessage('Holiday saved');
    await reloadHolidays();
  }

  async function deleteHoliday(id: string) {
    await api.deleteBranchHoliday(id);
    setMessage('Holiday removed');
    await reloadHolidays();
  }

  async function addBreak() {
    if (!breakForm.barberId) return;
    await api.addBarberBreak(breakForm.barberId, {
      dayOfWeek: Number(breakForm.dayOfWeek),
      startTime: breakForm.startTime,
      endTime: breakForm.endTime,
      label: breakForm.label,
    });
    setMessage('Break saved');
    await reloadBreaks(breakForm.barberId);
  }

  async function deleteBreak(id: string) {
    await api.deleteBarberBreak(id);
    setMessage('Break removed');
    if (breakForm.barberId) await reloadBreaks(breakForm.barberId);
  }

  async function addTimeOff() {
    if (!timeOffForm.barberId || !timeOffForm.startDate || !timeOffForm.endDate) return;
    await api.addBarberTimeOff(timeOffForm.barberId, timeOffForm);
    setMessage('Time off saved');
    await reloadTimeOff(timeOffForm.barberId);
  }

  async function deleteTimeOff(id: string) {
    await api.deleteBarberTimeOff(id);
    setMessage('Time off removed');
    if (timeOffForm.barberId) await reloadTimeOff(timeOffForm.barberId);
  }

  const dayLabel = (day: number) => DAYS.find((d) => d.value === String(day))?.label ?? `Day ${day}`;

  return (
    <div className="animate-fade-in space-y-8">
      <PageHeader
        icon={CalendarDays}
        title="Booking Availability"
        subtitle={`Holidays, breaks, and time off for ${branchName}`}
      />

      {message && (
        <div className="rounded-2xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800">
          {message}
        </div>
      )}

      <PermissionGate permission="services.manage">
        <section className="card space-y-4 p-6">
          <div className="flex items-center gap-2">
            <CalendarDays size={18} className="text-brand" />
            <h2 className="font-display text-lg font-bold">Branch holidays</h2>
          </div>
          <div className="grid gap-4 md:grid-cols-3">
            <FormField label="Date">
              <Input type="date" value={holidayForm.holidayDate} onChange={(e) => setHolidayForm({ ...holidayForm, holidayDate: e.target.value })} />
            </FormField>
            <FormField label="Name">
              <Input value={holidayForm.name} onChange={(e) => setHolidayForm({ ...holidayForm, name: e.target.value })} placeholder="Ethiopian New Year" />
            </FormField>
            <div className="flex items-end">
              <button type="button" className="btn-primary w-full" onClick={addHoliday}>
                Add holiday
              </button>
            </div>
          </div>
          <ul className="divide-y divide-gray-100">
            {(holidays ?? []).map((h) => (
              <li key={h.id} className="flex items-center justify-between py-3 text-sm">
                <span>{h.holidayDate}</span>
                <span className="text-gray-500">{h.name ?? 'Holiday'}</span>
                <button type="button" className="btn-secondary !px-2 !py-1" onClick={() => deleteHoliday(h.id)}>
                  <Trash2 size={14} />
                </button>
              </li>
            ))}
          </ul>
        </section>

        <section className="card space-y-4 p-6">
          <div className="flex items-center gap-2">
            <Coffee size={18} className="text-brand" />
            <h2 className="font-display text-lg font-bold">Barber breaks</h2>
          </div>
          <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-3">
            <FormField label="Barber">
              <Select
                value={breakForm.barberId}
                onChange={(barberId) => setBreakForm({ ...breakForm, barberId })}
                options={(barbers ?? []).map((b) => ({ value: b.id, label: b.fullName }))}
                placeholder="Select barber"
              />
            </FormField>
            <FormField label="Day">
              <Select
                value={breakForm.dayOfWeek}
                onChange={(dayOfWeek) => setBreakForm({ ...breakForm, dayOfWeek })}
                options={DAYS}
              />
            </FormField>
            <FormField label="Start">
              <Input type="time" value={breakForm.startTime} onChange={(e) => setBreakForm({ ...breakForm, startTime: e.target.value })} />
            </FormField>
            <FormField label="End">
              <Input type="time" value={breakForm.endTime} onChange={(e) => setBreakForm({ ...breakForm, endTime: e.target.value })} />
            </FormField>
            <FormField label="Label">
              <Input value={breakForm.label} onChange={(e) => setBreakForm({ ...breakForm, label: e.target.value })} />
            </FormField>
            <div className="flex items-end">
              <button type="button" className="btn-primary w-full" onClick={addBreak}>
                Add break
              </button>
            </div>
          </div>
          <ul className="divide-y divide-gray-100">
            {breaks.map((b) => (
              <li key={b.id} className="flex items-center justify-between py-3 text-sm">
                <span>
                  {dayLabel(b.dayOfWeek)} {String(b.startTime).slice(0, 5)}–{String(b.endTime).slice(0, 5)}
                </span>
                <span className="text-gray-500">{b.label ?? 'Break'}</span>
                <button type="button" className="btn-secondary !px-2 !py-1" onClick={() => deleteBreak(b.id)}>
                  <Trash2 size={14} />
                </button>
              </li>
            ))}
          </ul>
        </section>

        <section className="card space-y-4 p-6">
          <div className="flex items-center gap-2">
            <Plane size={18} className="text-brand" />
            <h2 className="font-display text-lg font-bold">Barber time off</h2>
          </div>
          <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-3">
            <FormField label="Barber">
              <Select
                value={timeOffForm.barberId}
                onChange={(barberId) => setTimeOffForm({ ...timeOffForm, barberId })}
                options={(barbers ?? []).map((b) => ({ value: b.id, label: b.fullName }))}
                placeholder="Select barber"
              />
            </FormField>
            <FormField label="Start date">
              <Input type="date" value={timeOffForm.startDate} onChange={(e) => setTimeOffForm({ ...timeOffForm, startDate: e.target.value })} />
            </FormField>
            <FormField label="End date">
              <Input type="date" value={timeOffForm.endDate} onChange={(e) => setTimeOffForm({ ...timeOffForm, endDate: e.target.value })} />
            </FormField>
            <FormField label="Reason">
              <Input value={timeOffForm.reason} onChange={(e) => setTimeOffForm({ ...timeOffForm, reason: e.target.value })} />
            </FormField>
            <div className="flex items-end">
              <button type="button" className="btn-primary w-full" onClick={addTimeOff}>
                Add time off
              </button>
            </div>
          </div>
          <ul className="divide-y divide-gray-100">
            {timeOff.map((t) => (
              <li key={t.id} className="flex items-center justify-between py-3 text-sm">
                <span>
                  {t.startDate} – {t.endDate}
                </span>
                <span className="text-gray-500">{t.reason ?? 'Time off'}</span>
                <button type="button" className="btn-secondary !px-2 !py-1" onClick={() => deleteTimeOff(t.id)}>
                  <Trash2 size={14} />
                </button>
              </li>
            ))}
          </ul>
        </section>
      </PermissionGate>
    </div>
  );
}
