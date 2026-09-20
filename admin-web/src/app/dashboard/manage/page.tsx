'use client';

import { Clock, Plus, Scissors, Trash2, User, UserX } from 'lucide-react';
import { useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { Modal } from '@/components/ui/Modal';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { Textarea } from '@/components/ui/Textarea';
import { Switch } from '@/components/ui/Switch';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import { useFetch } from '@/hooks/useFetch';
import type { AdminBarber, AdminService, BarberSchedule } from '@/lib/types';

const WEEKDAY_LABELS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

function defaultWeek(): BarberSchedule[] {
  return WEEKDAY_LABELS.map((label, i) => ({
    dayOfWeek: i + 1,
    dayLabel: label,
    startTime: '08:00',
    endTime: '20:00',
    active: i < 6,
  }));
}

function normalizeTime(value: string): string {
  if (!value) return '08:00';
  return value.length >= 5 ? value.slice(0, 5) : value;
}

export default function ManagePage() {
  const { selectedBranchId, context, can } = useErp();
  const sub = context?.subscription;
  const atBarberLimit = sub != null && sub.activeBarbers >= sub.maxBarbers;
  const canManageBarbers = can('barbers.manage');
  const [tab, setTab] = useState<'services' | 'barbers' | 'schedules'>('services');
  const [modalOpen, setModalOpen] = useState(false);
  const [mode, setMode] = useState<'service' | 'barber'>('service');
  const [editingService, setEditingService] = useState<AdminService | null>(null);
  const [editingBarber, setEditingBarber] = useState<AdminBarber | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [selectedBarber, setSelectedBarber] = useState<AdminBarber | null>(null);
  const [schedules, setSchedules] = useState<BarberSchedule[]>([]);
  const [schedulesLoading, setSchedulesLoading] = useState(false);
  const [schedulesSaving, setSchedulesSaving] = useState(false);
  const [serviceForm, setServiceForm] = useState({ name: '', description: '', durationMinutes: 30, priceEtb: 500 });
  const [barberForm, setBarberForm] = useState({
    fullName: '',
    phone: '',
    compensationType: 'COMMISSION',
    commissionRate: 40,
    monthlySalary: 0,
    chairRentWeekly: 0,
    isAvailable: true,
  });

  const branchName = context?.branches.find((b) => b.id === selectedBranchId)?.name ?? 'Branch';

  const { data, loading, reload } = useFetch(
    () =>
      selectedBranchId
        ? Promise.all([api.adminServices(selectedBranchId), api.adminBarbers(selectedBranchId)]).then(
            ([services, barbers]) => ({ services, barbers }),
          )
        : Promise.resolve({ services: [] as AdminService[], barbers: [] as AdminBarber[] }),
    [selectedBranchId],
  );

  function openServiceCreate() {
    setMode('service');
    setEditingService(null);
    setError(null);
    setServiceForm({ name: '', description: '', durationMinutes: 30, priceEtb: 500 });
    setModalOpen(true);
  }

  function openServiceEdit(s: AdminService) {
    setMode('service');
    setEditingService(s);
    setError(null);
    setServiceForm({
      name: s.name,
      description: s.description ?? '',
      durationMinutes: s.durationMinutes,
      priceEtb: s.priceEtb,
    });
    setModalOpen(true);
  }

  function openBarberCreate() {
    if (atBarberLimit) {
      setError(`Barber limit reached (${sub?.activeBarbers}/${sub?.maxBarbers} on ${sub?.planName}). Upgrade in Billing.`);
      return;
    }
    setMode('barber');
    setEditingBarber(null);
    setError(null);
    setBarberForm({
      fullName: '',
      phone: '',
      compensationType: 'COMMISSION',
      commissionRate: 40,
      monthlySalary: 0,
      chairRentWeekly: 0,
      isAvailable: true,
    });
    setModalOpen(true);
  }

  function openBarberEdit(b: AdminBarber) {
    setMode('barber');
    setEditingBarber(b);
    setError(null);
    setBarberForm({
      fullName: b.fullName,
      phone: b.phone ?? '',
      compensationType: b.compensationType ?? 'COMMISSION',
      commissionRate: b.commissionRate ?? 40,
      monthlySalary: b.monthlySalary ?? 0,
      chairRentWeekly: b.chairRentWeekly ?? 0,
      isAvailable: b.available ?? true,
    });
    setModalOpen(true);
  }

  async function loadSchedules(barber: AdminBarber) {
    setSelectedBarber(barber);
    setTab('schedules');
    setSchedulesLoading(true);
    setError(null);
    try {
      const rows = await api.getBarberSchedules(barber.id);
      if (!rows.length) {
        setSchedules(defaultWeek());
      } else {
        const byDay = new Map(rows.map((r) => [r.dayOfWeek, r]));
        setSchedules(
          WEEKDAY_LABELS.map((label, i) => {
            const day = i + 1;
            const existing = byDay.get(day);
            return {
              id: existing?.id,
              dayOfWeek: day,
              dayLabel: existing?.dayLabel || label,
              startTime: normalizeTime(existing?.startTime ?? '08:00'),
              endTime: normalizeTime(existing?.endTime ?? '20:00'),
              active: existing?.active ?? day <= 6,
            };
          }),
        );
      }
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not load schedule');
      setSchedules(defaultWeek());
    } finally {
      setSchedulesLoading(false);
    }
  }

  async function saveSchedules() {
    if (!selectedBarber) return;
    setSchedulesSaving(true);
    setError(null);
    try {
      const saved = await api.replaceBarberSchedules(
        selectedBarber.id,
        schedules.map((s) => ({
          dayOfWeek: s.dayOfWeek,
          startTime: normalizeTime(s.startTime),
          endTime: normalizeTime(s.endTime),
          active: s.active,
        })),
      );
      setSchedules(
        saved.map((s) => ({
          ...s,
          dayLabel: s.dayLabel || WEEKDAY_LABELS[s.dayOfWeek - 1] || `Day ${s.dayOfWeek}`,
          startTime: normalizeTime(s.startTime),
          endTime: normalizeTime(s.endTime),
        })),
      );
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not save schedule');
    } finally {
      setSchedulesSaving(false);
    }
  }

  async function toggleBarberAvailable(b: AdminBarber) {
    setError(null);
    try {
      await api.updateBarber(b.id, {
        fullName: b.fullName,
        phone: b.phone ?? '',
        compensationType: b.compensationType,
        commissionRate: b.commissionRate,
        monthlySalary: b.monthlySalary,
        chairRentWeekly: b.chairRentWeekly,
        isAvailable: !(b.available ?? true),
      });
      reload();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not update barber');
    }
  }

  async function save() {
    if (!selectedBranchId) return;
    setError(null);
    try {
      if (mode === 'service') {
        if (editingService) {
          await api.updateService(editingService.id, serviceForm);
        } else {
          await api.createService(selectedBranchId, serviceForm);
        }
      } else if (editingBarber) {
        await api.updateBarber(editingBarber.id, barberForm);
      } else {
        await api.createBarber(selectedBranchId, barberForm);
      }
      setModalOpen(false);
      reload();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not save');
    }
  }

  async function removeService(id: string) {
    await api.deleteService(id);
    reload();
  }

  if (!selectedBranchId) return <div className="card text-gray-500">Select a branch to manage catalog.</div>;
  if (loading || !data) return <LoadingGrid cards={2} variant="bento" />;

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Scissors}
        title={`Catalog — ${branchName}`}
        subtitle="Services, barbers, compensation, and weekly schedules"
        action={
          tab !== 'schedules' ? (
            <PermissionGate permission={tab === 'services' ? 'services.manage' : 'barbers.manage'}>
              <button
                type="button"
                className="btn-primary"
                disabled={tab === 'barbers' && atBarberLimit}
                onClick={tab === 'services' ? openServiceCreate : openBarberCreate}
              >
                <Plus size={16} />
                Add {tab === 'services' ? 'service' : 'barber'}
              </button>
            </PermissionGate>
          ) : (
            <PermissionGate permission="barbers.manage">
              <button
                type="button"
                className="btn-primary"
                disabled={!selectedBarber || schedulesSaving}
                onClick={saveSchedules}
              >
                {schedulesSaving ? 'Saving…' : 'Save schedule'}
              </button>
            </PermissionGate>
          )
        }
      />

      {sub && (
        <p className={`mb-4 text-sm ${atBarberLimit ? 'text-amber-700' : 'text-gray-500'}`}>
          {sub.planName}: {sub.activeBarbers}/{sub.maxBarbers} barbers
          {atBarberLimit ? ' — limit reached, upgrade in Billing' : ''}
        </p>
      )}

      {error && !modalOpen && (
        <p className="mb-4 rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-800">{error}</p>
      )}

      <div className="tab-pills mb-8">
        {([
          { id: 'services' as const, label: `services (${data.services.length})` },
          { id: 'barbers' as const, label: `barbers (${data.barbers.length})` },
          { id: 'schedules' as const, label: 'schedules' },
        ]).map((t) => (
          <button
            key={t.id}
            type="button"
            onClick={() => setTab(t.id)}
            className={`tab-pill ${tab === t.id ? 'tab-pill-active' : ''}`}
          >
            {t.label}
          </button>
        ))}
      </div>

      {tab === 'services' && (
        <div className="space-y-3">
          {data.services.map((s) => (
            <div key={s.id} className="card flex flex-wrap items-center justify-between gap-4">
              <div>
                <p className="font-display text-lg font-bold text-gray-900">{s.name}</p>
                <p className="mt-1 flex items-center gap-1 text-xs text-gray-500">
                  <Clock size={12} />
                  {s.durationMinutes} min · {s.priceEtb.toLocaleString()} ETB
                </p>
              </div>
              <PermissionGate permission="services.manage">
                <div className="flex gap-2">
                  <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => openServiceEdit(s)}>Edit</button>
                  <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => removeService(s.id)}>
                    <Trash2 size={14} />
                  </button>
                </div>
              </PermissionGate>
            </div>
          ))}
        </div>
      )}

      {tab === 'barbers' && (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {data.barbers.map((b) => (
            <div key={b.id} className="card">
              <div className="flex items-center gap-4">
                <div className="flex h-14 w-14 items-center justify-center rounded-2xl bg-amber-50 text-brand-dark ring-1 ring-amber-200/60">
                  <User size={24} />
                </div>
                <div>
                  <p className="font-display text-lg font-bold text-gray-900">{b.fullName}</p>
                  {b.compensationType && <Badge variant="neutral">{b.compensationType}</Badge>}
                  <p className="mt-1 text-xs text-gray-500">{b.available === false ? 'Unavailable' : 'Available'}</p>
                </div>
              </div>
              <PermissionGate permission="barbers.manage">
                <div className="mt-4 flex flex-wrap gap-2">
                  <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => openBarberEdit(b)}>
                    Edit
                  </button>
                  <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => loadSchedules(b)}>
                    Schedule
                  </button>
                  <button
                    type="button"
                    className="btn-secondary !px-3 !py-1.5 text-xs"
                    onClick={() => toggleBarberAvailable(b)}
                    title={b.available === false ? 'Activate' : 'Deactivate'}
                  >
                    <UserX size={14} />
                    {b.available === false ? 'Activate' : 'Deactivate'}
                  </button>
                </div>
              </PermissionGate>
            </div>
          ))}
        </div>
      )}

      {tab === 'schedules' && (
        <div className="space-y-4">
          {!selectedBarber ? (
            <div className="card text-gray-500">
              Pick a barber from the Barbers tab, or choose one below.
              <div className="mt-4 flex flex-wrap gap-2">
                {data.barbers.map((b) => (
                  <button
                    key={b.id}
                    type="button"
                    className="btn-secondary !px-3 !py-1.5 text-xs"
                    onClick={() => loadSchedules(b)}
                  >
                    {b.fullName}
                  </button>
                ))}
              </div>
            </div>
          ) : schedulesLoading ? (
            <div className="text-gray-500">Loading schedule…</div>
          ) : (
            <>
              <p className="text-sm text-gray-600">
                Weekly hours for <span className="font-semibold text-gray-900">{selectedBarber.fullName}</span>
              </p>
              <div className="space-y-3">
                {schedules.map((s, index) => (
                  <div key={s.dayOfWeek} className="card flex flex-wrap items-center gap-4">
                    <div className="min-w-[7rem] font-semibold text-gray-900">
                      {s.dayLabel || WEEKDAY_LABELS[s.dayOfWeek - 1]}
                    </div>
                    <Input
                      type="time"
                      className="w-auto"
                      value={normalizeTime(s.startTime)}
                      disabled={!canManageBarbers || !s.active}
                      onChange={(e) => {
                        const next = [...schedules];
                        next[index] = { ...s, startTime: e.target.value };
                        setSchedules(next);
                      }}
                    />
                    <span className="text-gray-400">–</span>
                    <Input
                      type="time"
                      className="w-auto"
                      value={normalizeTime(s.endTime)}
                      disabled={!canManageBarbers || !s.active}
                      onChange={(e) => {
                        const next = [...schedules];
                        next[index] = { ...s, endTime: e.target.value };
                        setSchedules(next);
                      }}
                    />
                    <Switch
                      checked={s.active}
                      disabled={!canManageBarbers}
                      onChange={(active) => {
                        const next = [...schedules];
                        next[index] = { ...s, active };
                        setSchedules(next);
                      }}
                      label="Active"
                    />
                  </div>
                ))}
              </div>
            </>
          )}
        </div>
      )}

      <Modal open={modalOpen} onClose={() => setModalOpen(false)} title={mode === 'service' ? (editingService ? 'Edit service' : 'New service') : (editingBarber ? 'Edit barber' : 'New barber')}>
        {error && <p className="mb-3 text-sm text-red-600">{error}</p>}
        {mode === 'service' ? (
          <div className="space-y-4">
            <FormField label="Name">
              <Input
                placeholder="Haircut"
                value={serviceForm.name}
                onChange={(e) => setServiceForm({ ...serviceForm, name: e.target.value })}
              />
            </FormField>
            <FormField label="Description">
              <Textarea
                placeholder="What's included in this service"
                value={serviceForm.description}
                onChange={(e) => setServiceForm({ ...serviceForm, description: e.target.value })}
                rows={2}
              />
            </FormField>
            <FormField label="Duration (min)">
              <Input
                type="number"
                min={1}
                value={serviceForm.durationMinutes}
                onChange={(e) => setServiceForm({ ...serviceForm, durationMinutes: Number(e.target.value) })}
              />
            </FormField>
            <FormField label="Price (ETB)">
              <Input
                type="number"
                min={0}
                value={serviceForm.priceEtb}
                onChange={(e) => setServiceForm({ ...serviceForm, priceEtb: Number(e.target.value) })}
              />
            </FormField>
          </div>
        ) : (
          <div className="space-y-4">
            <FormField label="Full name">
              <Input
                placeholder="Barber name"
                value={barberForm.fullName}
                onChange={(e) => setBarberForm({ ...barberForm, fullName: e.target.value })}
              />
            </FormField>
            <FormField label="Phone">
              <Input
                placeholder="+251…"
                value={barberForm.phone}
                onChange={(e) => setBarberForm({ ...barberForm, phone: e.target.value })}
              />
            </FormField>
            <FormField label="Compensation">
              <Select
                value={barberForm.compensationType}
                onChange={(compensationType) => setBarberForm({ ...barberForm, compensationType })}
                options={[
                  { value: 'COMMISSION', label: 'Commission' },
                  { value: 'FIXED_SALARY', label: 'Fixed salary' },
                  { value: 'CHAIR_RENTAL', label: 'Chair rental' },
                ]}
              />
            </FormField>
            {(barberForm.compensationType === 'COMMISSION' || barberForm.compensationType === 'HYBRID') && (
              <FormField label="Commission %">
                <Input
                  type="number"
                  min={0}
                  max={100}
                  value={barberForm.commissionRate}
                  onChange={(e) => setBarberForm({ ...barberForm, commissionRate: Number(e.target.value) })}
                />
              </FormField>
            )}
            {barberForm.compensationType === 'FIXED_SALARY' && (
              <FormField label="Monthly salary (ETB)">
                <Input
                  type="number"
                  min={0}
                  value={barberForm.monthlySalary}
                  onChange={(e) => setBarberForm({ ...barberForm, monthlySalary: Number(e.target.value) })}
                />
              </FormField>
            )}
            {barberForm.compensationType === 'CHAIR_RENTAL' && (
              <FormField label="Weekly chair rent (ETB)">
                <Input
                  type="number"
                  min={0}
                  value={barberForm.chairRentWeekly}
                  onChange={(e) => setBarberForm({ ...barberForm, chairRentWeekly: Number(e.target.value) })}
                />
              </FormField>
            )}
            <Switch
              checked={barberForm.isAvailable}
              onChange={(isAvailable) => setBarberForm({ ...barberForm, isAvailable })}
              label="Available"
            />
          </div>
        )}
        <button type="button" className="btn-primary mt-4 w-full" onClick={save}>Save</button>
      </Modal>
    </div>
  );
}
