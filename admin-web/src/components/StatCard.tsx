import type { LucideIcon } from 'lucide-react';

export function StatCard({
  label,
  value,
  hint,
  icon: Icon,
  accent = 'brand',
}: {
  label: string;
  value: string;
  hint?: string;
  icon?: LucideIcon;
  accent?: 'brand' | 'green' | 'blue' | 'neutral';
  /** @deprecated Light theme only */
  variant?: 'dark' | 'light' | 'gradient';
}) {
  const accentClass = {
    brand: 'text-brand-dark bg-amber-50 ring-amber-200/60',
    green: 'text-emerald-700 bg-emerald-50 ring-emerald-200/60',
    blue: 'text-sky-700 bg-sky-50 ring-sky-200/60',
    neutral: 'text-gray-700 bg-gray-100 ring-gray-200/60',
  }[accent];

  return (
    <div className="card animate-slide-up">
      <div className="flex items-start justify-between">
        <p className="label-caps">{label}</p>
        {Icon && (
          <div className={`rounded-xl p-2 ring-1 ${accentClass}`}>
            <Icon size={18} strokeWidth={1.75} />
          </div>
        )}
      </div>
      <p className="stat-value-brand mt-3">{value}</p>
      {hint && <p className="mt-1 text-xs text-gray-500">{hint}</p>}
    </div>
  );
}
