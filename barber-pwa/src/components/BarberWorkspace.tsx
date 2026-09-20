import { useCallback, useEffect, useState } from 'react';
import {
  BARBER_ID,
  BRANCH_ID,
  completeAppointment,
  fetchAndCacheBarberData,
  getLiveShop,
  logout,
  updateStatus,
} from '../lib/api';
import { displayNameFromEmail, timeGreeting } from '../lib/greeting';
import { getLastSync, getSyncQueue } from '../lib/db';
import { processSyncQueue } from '../lib/sync';
import type { AppointmentSummary, AuthSession, LiveShopStatus } from '../lib/types';
import { AppointmentStepper, nextAction } from './AppointmentStepper';
import { CheckoutPanel } from './CheckoutPanel';
import { StatusBar } from './StatusBar';
import { TodaySchedule } from './TodaySchedule';

export function BarberWorkspace({
  session,
  onLogout,
}: {
  session: AuthSession;
  onLogout: () => void;
}) {
  const [online, setOnline] = useState(navigator.onLine);
  const [next, setNext] = useState<AppointmentSummary | null>(null);
  const [today, setToday] = useState<AppointmentSummary[]>([]);
  const [fromCache, setFromCache] = useState(false);
  const [live, setLive] = useState<LiveShopStatus | null>(null);
  const [pendingSync, setPendingSync] = useState(0);
  const [lastSync, setLastSync] = useState<string | null>(null);
  const [message, setMessage] = useState('');
  const [loading, setLoading] = useState(true);
  const [paymentMethod, setPaymentMethod] = useState('CASH');
  const [loyaltyRedeem, setLoyaltyRedeem] = useState(0);
  const [tip, setTip] = useState(0);
  const [showCheckout, setShowCheckout] = useState(false);
  const [scheduleOpen, setScheduleOpen] = useState(false);
  const [acting, setActing] = useState(false);

  const name = displayNameFromEmail(session.email);

  const refresh = useCallback(async () => {
    const data = await fetchAndCacheBarberData(BARBER_ID);
    setNext(data.next);
    setToday(data.today);
    setFromCache(data.fromCache);
    setLive(await getLiveShop(BRANCH_ID));
    setLastSync(await getLastSync());
    setPendingSync((await getSyncQueue()).length);
    setLoading(false);
  }, []);

  const syncNow = useCallback(async () => {
    const { synced, failed } = await processSyncQueue();
    if (synced > 0) showToast(`Synced ${synced} action${synced > 1 ? 's' : ''}`);
    if (failed > 0) showToast(`${failed} still pending — try again`);
    await refresh();
  }, [refresh]);

  function showToast(text: string) {
    setMessage(text);
    setTimeout(() => setMessage(''), 3500);
  }

  useEffect(() => {
    refresh();
    const id = setInterval(refresh, 30000);
    return () => clearInterval(id);
  }, [refresh]);

  useEffect(() => {
    const goOnline = () => { setOnline(true); syncNow(); };
    const goOffline = () => setOnline(false);
    window.addEventListener('online', goOnline);
    window.addEventListener('offline', goOffline);
    return () => {
      window.removeEventListener('online', goOnline);
      window.removeEventListener('offline', goOffline);
    };
  }, [syncNow]);

  async function handleAction(action: string) {
    if (!next || acting) return;

    if (action === 'CHECKOUT') {
      setShowCheckout(true);
      return;
    }

    setActing(true);
    const res = await updateStatus(next.id, action);
    showToast(res.queued ? `Saved offline — will sync when back online` : `✓ ${action.replace('_', ' ').toLowerCase()}`);
    if (!res.queued) await refresh();
    else setPendingSync((await getSyncQueue()).length);
    setActing(false);
  }

  async function checkout() {
    if (!next || acting) return;
    setActing(true);
    const res = await completeAppointment(next.id, paymentMethod, tip, loyaltyRedeem);
    setShowCheckout(false);
    setTip(0);
    setLoyaltyRedeem(0);
    showToast(res.queued ? 'Checkout saved offline' : '✓ Service complete!');
    if (!res.queued) setNext(null);
    await refresh();
    setActing(false);
  }

  function handleLogout() {
    logout();
    onLogout();
  }

  const action = next ? nextAction(next.status) : null;

  return (
    <div className="app-shell animate-in">
      <header style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: 8 }}>
        <div>
          <p style={{ margin: 0, fontSize: 22, fontWeight: 700, color: 'var(--brand)' }}>
            {timeGreeting()}, {name}
          </p>
          <p style={{ margin: '2px 0 0', fontSize: 13, color: 'var(--text-dim)' }}>
            {live?.branchName ?? 'Your chair'} · {session.email}
          </p>
        </div>
        <button type="button" className="btn-ghost" onClick={handleLogout}>Out</button>
      </header>

      <StatusBar
        online={online}
        fromCache={fromCache}
        pendingSync={pendingSync}
        lastSync={lastSync}
        onSync={syncNow}
      />

      {live && (
        <div className="card" style={{ marginBottom: 16, display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <div>
            <p style={{ margin: 0, fontSize: 11, color: 'var(--text-dim)', letterSpacing: '0.08em', textTransform: 'uppercase' }}>Shop floor</p>
            <p style={{ margin: '4px 0 0', fontSize: 18, fontWeight: 600 }}>
              {live.activeChairs}/{live.totalChairs} chairs busy
            </p>
          </div>
          <div style={{ textAlign: 'right' }}>
            <p style={{ margin: 0, fontSize: 11, color: 'var(--text-dim)' }}>Today</p>
            <p style={{ margin: '4px 0 0', fontSize: 18, fontWeight: 700, color: 'var(--brand)' }}>
              {live.todayRevenueEtb.toLocaleString()} ETB
            </p>
          </div>
        </div>
      )}

      {/* Main focus card */}
      <div className={`card ${next ? 'card-highlight' : ''}`}>
        <p style={{ margin: 0, fontSize: 11, color: 'var(--brand)', letterSpacing: '0.1em', textTransform: 'uppercase', fontWeight: 600 }}>
          {loading ? 'Loading…' : next ? 'Up next' : 'All clear'}
        </p>

        {!loading && !next && (
          <div style={{ textAlign: 'center', padding: '24px 0' }}>
            <p style={{ fontSize: 48, margin: '0 0 8px' }}>☕</p>
            <p style={{ margin: 0, fontSize: 16, color: 'var(--text-muted)' }}>No more clients today</p>
            <p style={{ margin: '8px 0 0', fontSize: 13, color: 'var(--text-dim)' }}>Enjoy the break or check the schedule below</p>
          </div>
        )}

        {next && (
          <>
            <h2 style={{ margin: '8px 0 4px', fontSize: 26, fontWeight: 700 }}>{next.customerName}</h2>
            <p style={{ margin: 0, color: 'var(--text-muted)', fontSize: 15 }}>
              {next.serviceName} · {next.servicePriceEtb} ETB · {next.durationMinutes} min
            </p>
            {next.notes && (
              <p style={{ margin: '12px 0 0', padding: '10px 14px', borderRadius: 10, background: 'var(--surface-raised)', fontSize: 13, color: 'var(--text-muted)' }}>
                📝 {next.notes}
              </p>
            )}

            <AppointmentStepper status={next.status} />

            {!showCheckout && action && (
              <button
                type="button"
                className="btn-primary"
                disabled={acting}
                onClick={() => handleAction(action.action)}
              >
                {acting ? 'Working…' : `${action.label} →`}
              </button>
            )}
          </>
        )}
      </div>

      {showCheckout && next && (
        <CheckoutPanel
          appointment={next}
          paymentMethod={paymentMethod}
          loyaltyRedeem={loyaltyRedeem}
          tip={tip}
          onPaymentChange={setPaymentMethod}
          onLoyaltyChange={setLoyaltyRedeem}
          onTipChange={setTip}
          onComplete={checkout}
          onCancel={() => setShowCheckout(false)}
        />
      )}

      <TodaySchedule
        appointments={today}
        currentId={next?.id}
        expanded={scheduleOpen}
        onToggle={() => setScheduleOpen((v) => !v)}
      />

      {message && <div className="toast" role="status">{message}</div>}
    </div>
  );
}
