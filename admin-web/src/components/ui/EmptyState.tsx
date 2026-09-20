import type { LucideIcon } from 'lucide-react';

export function EmptyState({
  icon: Icon,
  title,
  description,
  action,
}: {
  icon: LucideIcon;
  title: string;
  description?: string;
  action?: React.ReactNode;
  /** @deprecated Light theme only */
  variant?: 'default' | 'light';
}) {
  return (
    <div className="card flex flex-col items-center justify-center border-dashed px-8 py-16 text-center animate-fade-in">
      <div className="mb-5 flex h-16 w-16 items-center justify-center rounded-3xl bg-amber-50 text-brand-dark ring-1 ring-amber-200/60">
        <Icon size={30} strokeWidth={1.5} />
      </div>
      <h3 className="font-display text-xl font-bold text-gray-900">{title}</h3>
      {description && <p className="mt-2 max-w-sm text-sm text-gray-500">{description}</p>}
      {action && <div className="mt-6">{action}</div>}
    </div>
  );
}
