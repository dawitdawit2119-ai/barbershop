import type { AppointmentSummary } from '../lib/types';

const LOYALTY_DISCOUNT: Record<number, number> = { 0: 0, 100: 50, 200: 100 };

export function CheckoutPanel({
  appointment,
  paymentMethod,
  loyaltyRedeem,
  tip,
  onPaymentChange,
  onLoyaltyChange,
  onTipChange,
  onComplete,
  onCancel,
}: {
  appointment: AppointmentSummary;
  paymentMethod: string;
  loyaltyRedeem: number;
  tip: number;
  onPaymentChange: (v: string) => void;
  onLoyaltyChange: (v: number) => void;
  onTipChange: (v: number) => void;
  onComplete: () => void;
  onCancel: () => void;
}) {
  const discount = LOYALTY_DISCOUNT[loyaltyRedeem] ?? 0;
  const total = Math.max(0, appointment.servicePriceEtb - discount + tip);

  return (
    <div className="card card-highlight animate-in" style={{ marginTop: 16 }}>
      <h3 style={{ margin: '0 0 4px', fontSize: 18 }}>Checkout</h3>
      <p style={{ margin: '0 0 20px', fontSize: 13, color: 'var(--text-dim)' }}>
        {appointment.customerName} · {appointment.serviceName}
      </p>

      <label className="label">Payment method</label>
      <select className="input" value={paymentMethod} onChange={(e) => onPaymentChange(e.target.value)} style={{ marginBottom: 16 }}>
        <option value="CASH">Cash</option>
        <option value="TELEBIRR">Telebirr (manual)</option>
        <option value="CBE">CBE Birr</option>
      </select>

      <label className="label">Tip (ETB)</label>
      <input
        type="number"
        min={0}
        step={10}
        className="input"
        value={tip || ''}
        placeholder="0"
        onChange={(e) => onTipChange(Number(e.target.value) || 0)}
        style={{ marginBottom: 16 }}
      />

      <label className="label">Loyalty points</label>
      <select className="input" value={loyaltyRedeem} onChange={(e) => onLoyaltyChange(Number(e.target.value))} style={{ marginBottom: 20 }}>
        <option value={0}>None</option>
        <option value={100}>100 pts (−50 ETB)</option>
        <option value={200}>200 pts (−100 ETB)</option>
      </select>

      <div style={{ background: 'var(--surface-raised)', borderRadius: 12, padding: 16, marginBottom: 20 }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 14, color: 'var(--text-muted)' }}>
          <span>Service</span>
          <span>{appointment.servicePriceEtb} ETB</span>
        </div>
        {discount > 0 && (
          <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 14, color: 'var(--success)', marginTop: 6 }}>
            <span>Loyalty</span>
            <span>−{discount} ETB</span>
          </div>
        )}
        {tip > 0 && (
          <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 14, color: 'var(--text-muted)', marginTop: 6 }}>
            <span>Tip</span>
            <span>+{tip} ETB</span>
          </div>
        )}
        <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 20, fontWeight: 700, color: 'var(--brand)', marginTop: 12, paddingTop: 12, borderTop: '1px solid var(--border)' }}>
          <span>Total</span>
          <span>{total} ETB</span>
        </div>
      </div>

      <div style={{ display: 'flex', gap: 10 }}>
        <button type="button" className="btn-primary" style={{ flex: 1 }} onClick={onComplete}>
          Complete · {total} ETB
        </button>
        <button type="button" className="btn-ghost" onClick={onCancel}>Cancel</button>
      </div>
    </div>
  );
}
