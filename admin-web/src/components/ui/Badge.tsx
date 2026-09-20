const styles = {
  success: 'bg-emerald-50 text-emerald-700 ring-emerald-200',
  warning: 'bg-amber-50 text-amber-800 ring-amber-200',
  danger: 'bg-red-50 text-red-700 ring-red-200',
  info: 'bg-sky-50 text-sky-700 ring-sky-200',
  brand: 'bg-amber-50 text-brand-dark ring-amber-200',
  neutral: 'bg-gray-100 text-gray-600 ring-gray-200',
} as const;

export function Badge({
  children,
  variant = 'neutral',
  pulse,
}: {
  children: React.ReactNode;
  variant?: keyof typeof styles;
  pulse?: boolean;
}) {
  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full px-2.5 py-0.5 text-xs font-semibold ring-1 ring-inset ${styles[variant]} ${pulse ? 'animate-pulse-soft' : ''}`}
    >
      {children}
    </span>
  );
}
