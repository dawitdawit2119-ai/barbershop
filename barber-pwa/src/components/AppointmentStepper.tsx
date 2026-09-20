const STEPS = [
  { key: 'booked', label: 'Booked' },
  { key: 'arrived', label: 'Arrived' },
  { key: 'service', label: 'Cutting' },
  { key: 'done', label: 'Done' },
] as const;

function stepIndex(status: string): number {
  switch (status) {
    case 'BOOKED':
    case 'PENDING_PAYMENT':
      return 0;
    case 'ARRIVED':
      return 1;
    case 'IN_SERVICE':
      return 2;
    case 'COMPLETED':
      return 3;
    default:
      return 0;
  }
}

export function AppointmentStepper({ status }: { status: string }) {
  const current = stepIndex(status);
  const progress = current >= 3 ? 100 : (current / (STEPS.length - 1)) * 80;

  return (
    <div className="stepper">
      <div className="stepper-progress" style={{ width: `${progress}%` }} />
      {STEPS.map((step, i) => {
        const done = i < current;
        const active = i === current;
        return (
          <div key={step.key} className={`step ${done ? 'done' : ''} ${active ? 'active' : ''}`}>
            <div className="step-circle">{done ? '✓' : i + 1}</div>
            <span className="step-label">{step.label}</span>
          </div>
        );
      })}
    </div>
  );
}

export function nextAction(status: string): { label: string; action: string } | null {
  switch (status) {
    case 'BOOKED':
    case 'PENDING_PAYMENT':
      return { label: 'Customer arrived', action: 'ARRIVED' };
    case 'ARRIVED':
      return { label: 'Start cutting', action: 'IN_SERVICE' };
    case 'IN_SERVICE':
      return { label: 'Checkout & complete', action: 'CHECKOUT' };
    default:
      return null;
  }
}
