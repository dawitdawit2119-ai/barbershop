'use client';

import type { LucideIcon } from 'lucide-react';

const ACCENTS = {
  brand: 'border-l-brand',
  emerald: 'border-l-emerald-500',
  sky: 'border-l-sky-500',
  amber: 'border-l-amber-500',
} as const;

export function KpiStrip({
  items,
}: {
  items: {
    label: string;
    value: string;
    hint?: string;
    icon: LucideIcon;
    accent?: keyof typeof ACCENTS;
  }[];
}) {
  return (
    <div className="mb-8 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
      {items.map((item, i) => {
        const Icon = item.icon;
        const accent = item.accent ?? 'brand';

        return (
          <div
            key={item.label}
            className={`kpi-tile animate-slide-up border-l-4 ${ACCENTS[accent]} pl-4`}
            style={{ animationDelay: `${i * 80}ms` }}
          >
            <div className="flex items-start justify-between">
              <p className="label-caps">{item.label}</p>
              <div className="rounded-xl bg-gray-50 p-2 text-gray-600 ring-1 ring-gray-200/80">
                <Icon size={18} />
              </div>
            </div>
            <p className="stat-value mt-4">{item.value}</p>
            {item.hint && <p className="mt-1 text-xs text-gray-500">{item.hint}</p>}
          </div>
        );
      })}
    </div>
  );
}
