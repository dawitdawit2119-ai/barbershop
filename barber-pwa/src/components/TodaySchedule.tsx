import { formatTime } from '../lib/greeting';
import type { AppointmentSummary } from '../lib/types';

export function TodaySchedule({
  appointments,
  currentId,
  expanded,
  onToggle,
}: {
  appointments: AppointmentSummary[];
  currentId?: string;
  expanded: boolean;
  onToggle: () => void;
}) {
  if (appointments.length === 0) return null;

  const upcoming = appointments.filter((a) => a.status !== 'COMPLETED');

  return (
    <div className="card animate-in" style={{ marginTop: 16 }}>
      <button
        type="button"
        onClick={onToggle}
        style={{
          display: 'flex',
          width: '100%',
          justifyContent: 'space-between',
          alignItems: 'center',
          background: 'none',
          border: 'none',
          color: 'inherit',
          padding: 0,
          cursor: 'pointer',
        }}
      >
        <div>
          <p style={{ margin: 0, fontSize: 12, color: 'var(--text-dim)', letterSpacing: '0.08em', textTransform: 'uppercase' }}>
            Today&apos;s schedule
          </p>
          <p style={{ margin: '4px 0 0', fontSize: 15, fontWeight: 600 }}>
            {upcoming.length} appointment{upcoming.length !== 1 ? 's' : ''} left
          </p>
        </div>
        <span style={{ color: 'var(--brand)', fontSize: 20 }}>{expanded ? '−' : '+'}</span>
      </button>

      {expanded && (
        <div style={{ marginTop: 16 }}>
          {appointments.map((a) => {
            const isCurrent = a.id === currentId;
            const done = a.status === 'COMPLETED';
            return (
              <div key={a.id} className="schedule-item">
                <span className="schedule-time">{formatTime(a.startTime)}</span>
                <div style={{ flex: 1, minWidth: 0 }}>
                  <p style={{ margin: 0, fontWeight: isCurrent ? 600 : 400, fontSize: 14 }}>
                    {a.customerName}
                  </p>
                  <p style={{ margin: '2px 0 0', fontSize: 12, color: 'var(--text-dim)' }}>
                    {a.serviceName} · {a.servicePriceEtb} ETB
                  </p>
                </div>
                <span className={`schedule-badge ${done ? 'done' : isCurrent ? 'current' : ''}`}>
                  {done ? 'Done' : isCurrent ? 'Now' : a.status.replace('_', ' ')}
                </span>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
