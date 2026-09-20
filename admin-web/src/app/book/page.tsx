'use client';

import Link from 'next/link';
import { ArrowLeft, CalendarCheck, Check, Loader2, MapPin, Scissors, Sparkles, User } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { PasswordInput } from '@/components/ui/PasswordInput';
import { Select } from '@/components/ui/Select';
import { getSession } from '@/lib/auth';
import {
  bookingApi,
  type BookingBarber,
  type BookingBranch,
  type BookingConfirmation,
  type BookingService,
  type FastestSlot,
} from '@/lib/booking-api';

type Step = 'auth' | 'branch' | 'service' | 'barber' | 'time' | 'done';

export default function BookPage() {
  const [step, setStep] = useState<Step>('auth');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  const [authMode, setAuthMode] = useState<'login' | 'register'>('login');
  const [loginForm, setLoginForm] = useState({ email: 'samuel@customer.et', password: 'password123' });
  const [registerForm, setRegisterForm] = useState({
    fullName: '',
    phone: '+2519',
    email: '',
    password: 'password123',
  });

  const [branches, setBranches] = useState<BookingBranch[]>([]);
  const [services, setServices] = useState<BookingService[]>([]);
  const [barbers, setBarbers] = useState<BookingBarber[]>([]);

  const [branch, setBranch] = useState<BookingBranch | null>(null);
  const [service, setService] = useState<BookingService | null>(null);
  const [barber, setBarber] = useState<BookingBarber | null>(null);
  const [anyBarber, setAnyBarber] = useState(false);
  const [date, setDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [slots, setSlots] = useState<string[]>([]);
  const [fastest, setFastest] = useState<FastestSlot | null>(null);
  const [slot, setSlot] = useState<string | null>(null);
  const [confirmation, setConfirmation] = useState<BookingConfirmation | null>(null);

  const loadBranches = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const data = await bookingApi.branches();
      setBranches(data);
      if (data.length === 1) {
        setBranch(data[0]);
        const catalog = await bookingApi.catalog(data[0].id);
        setServices(catalog.services);
        setBarbers(catalog.barbers);
        setStep('service');
      } else {
        setStep('branch');
      }
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not load branches');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    const session = getSession();
    if (session?.token && (session.role === 'CUSTOMER' || session.customerId)) {
      void loadBranches();
    }
  }, [loadBranches]);

  async function handleAuth() {
    setLoading(true);
    setError('');
    try {
      if (authMode === 'login') {
        await bookingApi.loginCustomer(loginForm.email, loginForm.password);
      } else {
        await bookingApi.registerCustomer(registerForm);
      }
      await loadBranches();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Authentication failed');
    } finally {
      setLoading(false);
    }
  }

  async function selectBranch(id: string) {
    const picked = branches.find((b) => b.id === id);
    if (!picked) return;
    setBranch(picked);
    setLoading(true);
    setError('');
    try {
      const catalog = await bookingApi.catalog(id);
      setServices(catalog.services);
      setBarbers(catalog.barbers);
      setStep('service');
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not load catalog');
    } finally {
      setLoading(false);
    }
  }

  async function loadTimes() {
    if (!branch || !service) return;
    setLoading(true);
    setError('');
    const dayStart = `${date}T06:00:00+03:00`;
    try {
      if (anyBarber) {
        const f = await bookingApi.fastest(branch.id, service.id, dayStart);
        setFastest(f);
        setSlot(f?.startTime ?? null);
        setSlots([]);
      } else if (barber) {
        const s = await bookingApi.slots(barber.id, service.id, dayStart);
        setSlots(s);
        setSlot(s[0] ?? null);
        setFastest(null);
      }
      setStep('time');
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not load slots');
    } finally {
      setLoading(false);
    }
  }

  async function confirmBooking() {
    if (!branch || !service || !slot) return;
    const barberId = anyBarber ? fastest?.barberId : barber?.id;
    if (!barberId) {
      setError('Pick a barber or fastest slot');
      return;
    }

    setLoading(true);
    setError('');
    try {
      const result = await bookingApi.create({
        branchId: branch.id,
        barberId,
        serviceId: service.id,
        startTime: slot,
      });
      setConfirmation(result);
      setStep('done');
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Booking failed');
    } finally {
      setLoading(false);
    }
  }

  const steps: Step[] = ['auth', 'branch', 'service', 'barber', 'time', 'done'];
  const stepIndex = steps.indexOf(step);

  return (
    <div className="relative min-h-screen bg-[#fbfbfd] text-[#1d1d1f]">

      <div className="relative z-10 mx-auto max-w-2xl px-5 py-8 lg:px-8 lg:py-12">
        <Link
          href="/"
          className="mb-8 inline-flex items-center gap-2 text-sm text-white/60 transition hover:text-brand"
        >
          <ArrowLeft size={16} />
          Back to experience
        </Link>

        <div className="mb-8">
          <p className="landing-kicker mb-3">Live booking</p>
          <h1 className="font-display text-3xl font-black tracking-tight sm:text-4xl">Reserve your chair</h1>
          <p className="mt-2 text-white/60">Real slots from the Kemekem API — confirm in seconds.</p>
        </div>

        <div className="mb-8 flex gap-2">
          {steps.slice(0, -1).map((s, i) => (
            <div
              key={s}
              className={`h-1.5 flex-1 rounded-full transition-colors ${
                i <= stepIndex ? 'bg-brand' : 'bg-white/10'
              }`}
            />
          ))}
        </div>

        {error && (
          <div className="mb-6 rounded-2xl border border-red-500/30 bg-red-500/10 px-4 py-3 text-sm text-red-200">
            {error}
          </div>
        )}

        <div className="landing-glass rounded-[2rem] p-6 sm:p-8">
          {loading && (
            <div className="mb-4 flex items-center gap-2 text-sm text-white/60">
              <Loader2 size={16} className="animate-spin" />
              Loading…
            </div>
          )}

          {step === 'auth' && (
            <div className="space-y-5">
              <div className="tab-pills !border-white/10 !bg-white/5">
                <button
                  type="button"
                  className={`tab-pill ${authMode === 'login' ? 'tab-pill-active' : 'text-white/60'}`}
                  onClick={() => setAuthMode('login')}
                >
                  Sign in
                </button>
                <button
                  type="button"
                  className={`tab-pill ${authMode === 'register' ? 'tab-pill-active' : 'text-white/60'}`}
                  onClick={() => setAuthMode('register')}
                >
                  New customer
                </button>
              </div>

              {authMode === 'login' ? (
                <>
                  <FormField label="Email">
                    <Input
                      type="email"
                      value={loginForm.email}
                      onChange={(e) => setLoginForm({ ...loginForm, email: e.target.value })}
                      className="!border-white/15 !bg-white/5 !text-white"
                    />
                  </FormField>
                  <FormField label="Password">
                    <PasswordInput
                      value={loginForm.password}
                      onChange={(password) => setLoginForm({ ...loginForm, password })}
                    />
                  </FormField>
                </>
              ) : (
                <>
                  <FormField label="Full name">
                    <Input
                      value={registerForm.fullName}
                      onChange={(e) => setRegisterForm({ ...registerForm, fullName: e.target.value })}
                      className="!border-white/15 !bg-white/5 !text-white"
                    />
                  </FormField>
                  <FormField label="Phone">
                    <Input
                      value={registerForm.phone}
                      onChange={(e) => setRegisterForm({ ...registerForm, phone: e.target.value })}
                      className="!border-white/15 !bg-white/5 !text-white"
                    />
                  </FormField>
                  <FormField label="Email">
                    <Input
                      type="email"
                      value={registerForm.email}
                      onChange={(e) => setRegisterForm({ ...registerForm, email: e.target.value })}
                      className="!border-white/15 !bg-white/5 !text-white"
                    />
                  </FormField>
                  <FormField label="Password">
                    <PasswordInput
                      value={registerForm.password}
                      onChange={(password) => setRegisterForm({ ...registerForm, password })}
                    />
                  </FormField>
                </>
              )}

              <button type="button" onClick={handleAuth} disabled={loading} className="btn-brand w-full">
                Continue to booking
              </button>
            </div>
          )}

          {step === 'branch' && (
            <div className="space-y-4">
              <FormField label="Choose branch">
                <Select
                  value={branch?.id ?? ''}
                  onChange={selectBranch}
                  options={branches.map((b) => ({
                    value: b.id,
                    label: b.name,
                    hint: `${b.area} · ${b.locationCity}`,
                  }))}
                  placeholder="Select a branch"
                  triggerClassName="!border-white/15 !bg-white/5 !text-white"
                />
              </FormField>
            </div>
          )}

          {step === 'service' && (
            <div className="space-y-3">
              <p className="label-caps text-white/50">Services at {branch?.name}</p>
              {services.map((s) => (
                <button
                  key={s.id}
                  type="button"
                  onClick={() => {
                    setService(s);
                    setStep('barber');
                  }}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-white/5 px-4 py-4 text-left transition hover:border-brand/40 hover:bg-brand/10"
                >
                  <span>
                    <span className="flex items-center gap-2 font-semibold">
                      <Scissors size={16} className="text-brand" />
                      {s.name}
                    </span>
                    <span className="mt-1 block text-xs text-white/50">
                      {s.durationMinutes} min · {Number(s.priceEtb).toLocaleString()} ETB
                    </span>
                  </span>
                </button>
              ))}
            </div>
          )}

          {step === 'barber' && (
            <div className="space-y-4">
              <button
                type="button"
                onClick={() => {
                  setAnyBarber(true);
                  setBarber(null);
                  void loadTimes();
                }}
                className="flex w-full items-center gap-3 rounded-2xl border border-brand/40 bg-brand/10 px-4 py-4 text-left"
              >
                <Sparkles size={18} className="text-brand" />
                <span>
                  <span className="block font-semibold">Fastest available</span>
                  <span className="text-xs text-white/60">We pick the earliest slot across barbers</span>
                </span>
              </button>
              {barbers.map((b) => (
                <button
                  key={b.id}
                  type="button"
                  disabled={!b.available}
                  onClick={() => {
                    setAnyBarber(false);
                    setBarber(b);
                    void loadTimes();
                  }}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-white/5 px-4 py-4 text-left transition hover:border-brand/40 disabled:opacity-40"
                >
                  <span className="flex items-center gap-2">
                    <User size={16} />
                    {b.fullName}
                  </span>
                  <span className="text-xs text-white/50">★ {Number(b.rating).toFixed(1)}</span>
                </button>
              ))}
            </div>
          )}

          {step === 'time' && (
            <div className="space-y-5">
              <FormField label="Date">
                <Input
                  type="date"
                  value={date}
                  onChange={(e) => setDate(e.target.value)}
                  className="!border-white/15 !bg-white/5 !text-white"
                />
              </FormField>
              <button type="button" onClick={loadTimes} className="btn-secondary w-full !text-white">
                Refresh slots
              </button>

              {anyBarber && fastest && (
                <button
                  type="button"
                  onClick={() => setSlot(fastest.startTime)}
                  className={`w-full rounded-2xl border px-4 py-4 text-left ${
                    slot === fastest.startTime ? 'border-brand bg-brand/15' : 'border-white/10 bg-white/5'
                  }`}
                >
                  <p className="font-semibold">{fastest.barberName}</p>
                  <p className="text-sm text-white/60">
                    {new Date(fastest.startTime).toLocaleString()} · {Number(fastest.priceEtb).toLocaleString()} ETB
                  </p>
                </button>
              )}

              {!anyBarber &&
                slots.map((s) => (
                  <button
                    key={s}
                    type="button"
                    onClick={() => setSlot(s)}
                    className={`w-full rounded-2xl border px-4 py-3 text-left text-sm ${
                      slot === s ? 'border-brand bg-brand/15' : 'border-white/10 bg-white/5'
                    }`}
                  >
                    {new Date(s).toLocaleString()}
                  </button>
                ))}

              <button
                type="button"
                disabled={!slot || loading}
                onClick={confirmBooking}
                className="btn-brand w-full"
              >
                Confirm booking
              </button>
            </div>
          )}

          {step === 'done' && confirmation && (
            <div className="space-y-5 text-center">
              <div className="mx-auto flex h-16 w-16 items-center justify-center rounded-full bg-emerald-500/20 text-emerald-400">
                <Check size={32} />
              </div>
              <h2 className="font-display text-2xl font-black">You&apos;re booked!</h2>
              <div className="rounded-2xl border border-white/10 bg-white/5 p-4 text-left text-sm space-y-2">
                <p className="flex items-center gap-2">
                  <MapPin size={14} className="text-brand" /> {confirmation.branchName}
                </p>
                <p className="flex items-center gap-2">
                  <Scissors size={14} className="text-brand" /> {confirmation.serviceName} with {confirmation.barberName}
                </p>
                <p className="flex items-center gap-2">
                  <CalendarCheck size={14} className="text-brand" />{' '}
                  {new Date(confirmation.startTime).toLocaleString()}
                </p>
                <p className="font-bold text-brand">{Number(confirmation.priceEtb).toLocaleString()} ETB</p>
              </div>
              <Link href="/" className="btn-secondary inline-flex !text-white">
                Back to home
              </Link>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
