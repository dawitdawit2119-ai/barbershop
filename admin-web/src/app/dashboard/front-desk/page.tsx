'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { CalendarClock, MoreVertical, Receipt, RefreshCw, UserPlus } from 'lucide-react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { Modal } from '@/components/ui/Modal';
import { PermissionGate } from '@/components/PermissionGate';
import { Select } from '@/components/ui/Select';
import { useErp } from '@/contexts/ErpContext';
import type { AppointmentSummary, QueueEntry } from '@/lib/types';

function todayDateParam() {
  return new Date().toISOString().slice(0, 10);
}

function formatTime(iso?: string) {
  if (!iso) return '--:--';
  return new Date(iso).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
}

export default function FrontDeskPage() {
  const { selectedBranchId } = useErp();
  const [appointments, setAppointments] = useState<AppointmentSummary[]>([]);
  const [queue, setQueue] = useState<QueueEntry[]>([]);
  const [loading, setLoading] = useState(true);
  const [menuOpen, setMenuOpen] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [walkInOpen, setWalkInOpen] = useState(false);
  const [walkInName, setWalkInName] = useState('');
  const [walkInPhone, setWalkInPhone] = useState('+251');

  const [bookOpen, setBookOpen] = useState(false);
  const [bookName, setBookName] = useState('');
  const [bookPhone, setBookPhone] = useState('+251');
  const [serviceId, setServiceId] = useState('');
  const [barberId, setBarberId] = useState('');
  const [slots, setSlots] = useState<string[]>([]);
  const [selectedSlot, setSelectedSlot] = useState('');
  const [services, setServices] = useState<Array<{ value: string; label: string }>>([]);
  const [barbers, setBarbers] = useState<Array<{ value: string; label: string }>>([]);

  const [checkoutOpen, setCheckoutOpen] = useState(false);
  const [checkoutAppt, setCheckoutAppt] = useState<AppointmentSummary | null>(null);
  const [paymentMethod, setPaymentMethod] = useState('CASH');
  const [tip, setTip] = useState('0');

  const [rescheduleOpen, setRescheduleOpen] = useState(false);
  const [rescheduleAppt, setRescheduleAppt] = useState<AppointmentSummary | null>(null);
  const [rescheduleAt, setRescheduleAt] = useState('');

  const load = useCallback(async () => {
    if (!selectedBranchId) return;
    setLoading(true);
    setError(null);
    try {
      const barberList = await api.adminBarbers(selectedBranchId);
      const [queueItems, ...apptLists] = await Promise.all([
        api.activeQueue(selectedBranchId),
        ...barberList.map((b) => api.barberTodayAppointments(b.id)),
      ]);
      const merged = apptLists.flat().sort((a, b) => {
        const at = a.startTime ? new Date(a.startTime).getTime() : 0;
        const bt = b.startTime ? new Date(b.startTime).getTime() : 0;
        return at - bt;
      });
      setQueue(queueItems);
      setAppointments(merged);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load front desk');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId]);

  useEffect(() => {
    load();
    const id = setInterval(load, 20000);
    return () => clearInterval(id);
  }, [load]);

  const canAct = useMemo(
    () => appointments.some((a) => a.status !== 'COMPLETED' && a.status !== 'CANCELLED'),
    [appointments],
  );

  async function openBookModal() {
    if (!selectedBranchId) return;
    setError(null);
    try {
      const catalog = await api.bookingCatalog(selectedBranchId);
      const serviceOpts = catalog.services.map((s) => ({
        value: s.id,
        label: `${s.name} (${s.priceEtb} ETB)`,
      }));
      const barberOpts = catalog.barbers.map((b) => ({ value: b.id, label: b.fullName }));
      setServices(serviceOpts);
      setBarbers(barberOpts);
      setServiceId(serviceOpts[0]?.value ?? '');
      setBarberId(barberOpts[0]?.value ?? '');
      setSlots([]);
      setSelectedSlot('');
      setBookName('');
      setBookPhone('+251');
      setBookOpen(true);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not load catalog');
    }
  }

  async function loadSlots(nextBarberId = barberId, nextServiceId = serviceId) {
    if (!nextBarberId || !nextServiceId) return;
    const list = await api.bookingSlots(nextBarberId, nextServiceId, todayDateParam());
    setSlots(list);
    setSelectedSlot(list[0] ?? '');
  }

  async function submitWalkIn() {
    if (!selectedBranchId) return;
    setBusy(true);
    setError(null);
    try {
      await api.joinQueue({
        branchId: selectedBranchId,
        customerName: walkInName.trim() || 'Walk-in Guest',
        customerPhone: walkInPhone.trim(),
      });
      setWalkInOpen(false);
      await load();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Walk-in failed');
    } finally {
      setBusy(false);
    }
  }

  async function submitBook() {
    if (!selectedBranchId || !selectedSlot) {
      setError('Phone and slot required');
      return;
    }
    setBusy(true);
    setError(null);
    try {
      const customer = await api.lookupOrCreateCustomer({
        phone: bookPhone.trim(),
        fullName: bookName.trim() || 'Walk-in Guest',
      });
      await api.createBooking({
        branchId: selectedBranchId,
        barberId,
        serviceId,
        startTime: selectedSlot,
        customerId: customer.id,
        notes: 'Booked by front desk',
      });
      setBookOpen(false);
      await load();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Booking failed');
    } finally {
      setBusy(false);
    }
  }

  async function updateStatus(appt: AppointmentSummary, status: string) {
    setMenuOpen(null);
    setBusy(true);
    try {
      await api.updateAppointmentStatus(appt.id, status);
      await load();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Status update failed');
    } finally {
      setBusy(false);
    }
  }

  async function seatQueue(item: QueueEntry) {
    setBusy(true);
    try {
      await api.updateQueueStatus(item.id, 'IN_CHAIR');
      await load();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not seat guest');
    } finally {
      setBusy(false);
    }
  }

  async function openCheckout(appt: AppointmentSummary) {
    setMenuOpen(null);
    let target = appt;
    if (appt.status !== 'IN_SERVICE') {
      await api.updateAppointmentStatus(appt.id, 'IN_SERVICE');
      target = { ...appt, status: 'IN_SERVICE' };
    }
    setCheckoutAppt(target);
    setPaymentMethod('CASH');
    setTip('0');
    setCheckoutOpen(true);
  }

  async function submitCheckout() {
    if (!checkoutAppt) return;
    setBusy(true);
    setError(null);
    try {
      await api.completeAppointment(checkoutAppt.id, {
        paymentMethod,
        tip: Number(tip) || 0,
        guardSides: '#2',
        neckline: 'Tapered',
      });
      setCheckoutOpen(false);
      await load();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Checkout failed');
    } finally {
      setBusy(false);
    }
  }

  function openReschedule(appt: AppointmentSummary) {
    setMenuOpen(null);
    setRescheduleAppt(appt);
    const base = appt.startTime ? new Date(appt.startTime) : new Date();
    base.setMinutes(0, 0, 0);
    base.setHours(Math.min(19, Math.max(8, base.getHours() + 1)));
    setRescheduleAt(base.toISOString().slice(0, 16));
    setRescheduleOpen(true);
  }

  async function submitReschedule() {
    if (!rescheduleAppt || !rescheduleAt) return;
    setBusy(true);
    setError(null);
    try {
      await api.rescheduleAppointment(rescheduleAppt.id, {
        startTime: new Date(rescheduleAt).toISOString(),
      });
      setRescheduleOpen(false);
      await load();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Reschedule failed');
    } finally {
      setBusy(false);
    }
  }

  if (!selectedBranchId) {
    return <div className="card text-gray-500">Select a branch to run the front desk.</div>;
  }
  if (loading && appointments.length === 0 && queue.length === 0) {
    return <LoadingGrid cards={3} variant="bento" />;
  }

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Receipt}
        title="Front Desk"
        subtitle="Book on behalf, walk-ins, check-in, no-show, and checkout"
        badge={<Badge variant="brand">{appointments.length} today</Badge>}
        action={
          <div className="flex flex-wrap gap-2">
            <button type="button" onClick={load} className="btn-secondary" disabled={busy}>
              <RefreshCw size={16} />
              Refresh
            </button>
            <PermissionGate permission="queue.manage">
              <button type="button" onClick={() => setWalkInOpen(true)} className="btn-secondary">
                <UserPlus size={16} />
                Walk-in
              </button>
              <button type="button" onClick={openBookModal} className="btn-primary">
                <CalendarClock size={16} />
                Book for customer
              </button>
            </PermissionGate>
          </div>
        }
      />

      {error && (
        <div className="mb-4 rounded-2xl border border-rose-200 bg-rose-50 px-4 py-3 text-sm text-rose-700">
          {error}
        </div>
      )}

      <div className="grid gap-6 xl:grid-cols-5">
        <section className="xl:col-span-2">
          <h2 className="page-section-title mb-4">Walk-in queue ({queue.length})</h2>
          {queue.length === 0 ? (
            <EmptyState icon={UserPlus} title="No one waiting" description="Add a walk-in when a guest arrives without a booking." />
          ) : (
            <div className="space-y-3">
              {queue.map((q) => (
                <div key={q.id} className="card flex items-center justify-between !p-4">
                  <div>
                    <p className="font-semibold text-gray-900">
                      #{q.queueNumber} {q.customerName}
                    </p>
                    <p className="text-xs text-gray-500">
                      {q.status} · ~{q.estimatedWaitMinutes ?? 0} min
                    </p>
                  </div>
                  <PermissionGate permission="queue.manage">
                    <button
                      type="button"
                      className="btn-secondary"
                      disabled={busy}
                      onClick={() => seatQueue(q)}
                    >
                      Seat
                    </button>
                  </PermissionGate>
                </div>
              ))}
            </div>
          )}
        </section>

        <section className="xl:col-span-3">
          <h2 className="page-section-title mb-4">Today&apos;s appointments</h2>
          {appointments.length === 0 ? (
            <EmptyState
              icon={Receipt}
              title="No appointments today"
              description="Book for a customer or wait for online bookings to appear."
            />
          ) : (
            <div className="space-y-3">
              {appointments.map((appt) => (
                <div key={appt.id} className="card flex items-start justify-between gap-3 !p-4">
                  <div>
                    <p className="font-semibold text-gray-900">{appt.customerName}</p>
                    <p className="text-sm text-gray-600">
                      {appt.serviceName} · {appt.barberName ?? 'Barber'} · {formatTime(appt.startTime)}
                    </p>
                    <div className="mt-2">
                      <Badge variant="neutral">{appt.status}</Badge>
                    </div>
                  </div>
                  <PermissionGate permission="queue.manage">
                    {appt.status !== 'COMPLETED' &&
                      appt.status !== 'CANCELLED' &&
                      appt.status !== 'NO_SHOW' && (
                        <div className="relative">
                          <button
                            type="button"
                            className="rounded-lg p-2 text-gray-500 hover:bg-gray-100"
                            onClick={() => setMenuOpen(menuOpen === appt.id ? null : appt.id)}
                          >
                            <MoreVertical size={16} />
                          </button>
                          {menuOpen === appt.id && (
                            <div className="absolute right-0 z-10 min-w-[160px] rounded-xl border border-gray-200 bg-white py-1 shadow-float">
                              {(appt.status === 'BOOKED' || appt.status === 'PENDING_PAYMENT') && (
                                <button
                                  type="button"
                                  className="block w-full px-3 py-2 text-left text-sm hover:bg-gray-50"
                                  onClick={() => updateStatus(appt, 'ARRIVED')}
                                >
                                  Check in
                                </button>
                              )}
                              {(appt.status === 'ARRIVED' ||
                                appt.status === 'BOOKED' ||
                                appt.status === 'PENDING_PAYMENT') && (
                                <button
                                  type="button"
                                  className="block w-full px-3 py-2 text-left text-sm hover:bg-gray-50"
                                  onClick={() => updateStatus(appt, 'IN_SERVICE')}
                                >
                                  Start service
                                </button>
                              )}
                              {(appt.status === 'IN_SERVICE' || appt.status === 'ARRIVED') && (
                                <button
                                  type="button"
                                  className="block w-full px-3 py-2 text-left text-sm hover:bg-gray-50"
                                  onClick={() => openCheckout(appt)}
                                >
                                  Checkout
                                </button>
                              )}
                              {(appt.status === 'BOOKED' ||
                                appt.status === 'PENDING_PAYMENT' ||
                                appt.status === 'ARRIVED') && (
                                <>
                                  <button
                                    type="button"
                                    className="block w-full px-3 py-2 text-left text-sm hover:bg-gray-50"
                                    onClick={() => updateStatus(appt, 'NO_SHOW')}
                                  >
                                    Mark no-show
                                  </button>
                                  <button
                                    type="button"
                                    className="block w-full px-3 py-2 text-left text-sm hover:bg-gray-50"
                                    onClick={() => openReschedule(appt)}
                                  >
                                    Reschedule
                                  </button>
                                </>
                              )}
                            </div>
                          )}
                        </div>
                      )}
                  </PermissionGate>
                </div>
              ))}
            </div>
          )}
          {!canAct && appointments.length > 0 && (
            <p className="mt-3 text-xs text-gray-500">All appointments are settled for today.</p>
          )}
        </section>
      </div>

      <Modal open={walkInOpen} onClose={() => setWalkInOpen(false)} title="Add walk-in">
        <div className="space-y-4">
          <FormField label="Customer name">
            <Input value={walkInName} onChange={(e) => setWalkInName(e.target.value)} placeholder="Guest name" />
          </FormField>
          <FormField label="Phone">
            <Input value={walkInPhone} onChange={(e) => setWalkInPhone(e.target.value)} />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={submitWalkIn}>
            Add to queue
          </button>
        </div>
      </Modal>

      <Modal open={bookOpen} onClose={() => setBookOpen(false)} title="Book for customer" size="lg">
        <div className="space-y-4">
          <FormField label="Full name">
            <Input value={bookName} onChange={(e) => setBookName(e.target.value)} />
          </FormField>
          <FormField label="Phone">
            <Input value={bookPhone} onChange={(e) => setBookPhone(e.target.value)} />
          </FormField>
          <FormField label="Service">
            <Select
              value={serviceId}
              onChange={async (v) => {
                setServiceId(v);
                await loadSlots(barberId, v);
              }}
              options={services}
            />
          </FormField>
          <FormField label="Barber">
            <Select
              value={barberId}
              onChange={async (v) => {
                setBarberId(v);
                await loadSlots(v, serviceId);
              }}
              options={barbers}
            />
          </FormField>
          <button type="button" className="btn-secondary w-full" onClick={() => loadSlots()}>
            {selectedSlot
              ? `Slot: ${formatTime(selectedSlot)}`
              : "Load today's slots"}
          </button>
          {slots.length > 0 && (
            <div className="max-h-36 space-y-1 overflow-y-auto rounded-2xl border border-gray-200 p-2">
              {slots.slice(0, 12).map((slot) => (
                <button
                  key={slot}
                  type="button"
                  className={`block w-full rounded-xl px-3 py-2 text-left text-sm ${
                    selectedSlot === slot ? 'bg-brand/10 font-semibold text-brand-dark' : 'hover:bg-gray-50'
                  }`}
                  onClick={() => setSelectedSlot(slot)}
                >
                  {new Date(slot).toLocaleString([], {
                    weekday: 'short',
                    hour: '2-digit',
                    minute: '2-digit',
                  })}
                </button>
              ))}
            </div>
          )}
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={submitBook}>
            Create booking
          </button>
        </div>
      </Modal>

      <Modal open={checkoutOpen} onClose={() => setCheckoutOpen(false)} title="Checkout">
        <div className="space-y-4">
          {checkoutAppt && (
            <p className="text-sm text-gray-600">
              {checkoutAppt.customerName} · {checkoutAppt.serviceName} ·{' '}
              {checkoutAppt.servicePriceEtb.toLocaleString()} ETB
            </p>
          )}
          <FormField label="Payment method">
            <Select
              value={paymentMethod}
              onChange={setPaymentMethod}
              options={[
                { value: 'CASH', label: 'Cash' },
                { value: 'TELEBIRR', label: 'Telebirr' },
                { value: 'CBE_BIRR', label: 'CBE Birr' },
              ]}
            />
          </FormField>
          <FormField label="Tip (ETB)">
            <Input value={tip} onChange={(e) => setTip(e.target.value)} inputMode="decimal" />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={submitCheckout}>
            Complete sale
          </button>
        </div>
      </Modal>

      <Modal open={rescheduleOpen} onClose={() => setRescheduleOpen(false)} title="Reschedule">
        <div className="space-y-4">
          <FormField label="New start time" hint="Must fall within shop hours (08:00–20:00).">
            <Input
              type="datetime-local"
              value={rescheduleAt}
              onChange={(e) => setRescheduleAt(e.target.value)}
            />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={submitReschedule}>
            Save new time
          </button>
        </div>
      </Modal>
    </div>
  );
}
