'use client';

import { Building2, Circle, Scissors, Users } from 'lucide-react';

const QUEUE = [
  { name: 'Samuel T.', service: 'Skin fade + beard', wait: '4 min', status: 'In chair' },
  { name: 'Meron A.', service: 'Classic cut', wait: '12 min', status: 'Waiting' },
  { name: 'Dawit K.', service: 'Line up', wait: '18 min', status: 'Waiting' },
];

const CHAIRS = [
  { label: 'Chair 1', barber: 'Dawit', state: 'busy' },
  { label: 'Chair 2', barber: 'Yonas', state: 'busy' },
  { label: 'Chair 3', barber: 'Abel', state: 'free' },
  { label: 'Chair 4', barber: '—', state: 'off' },
];

export function DashboardPreview() {
  return (
    <div className="landing-preview-shell">
      <div className="landing-preview-chrome">
        <div className="flex items-center gap-2">
          <span className="h-2.5 w-2.5 rounded-full bg-[#ff5f57]" />
          <span className="h-2.5 w-2.5 rounded-full bg-[#febc2e]" />
          <span className="h-2.5 w-2.5 rounded-full bg-[#28c840]" />
        </div>
        <span className="mx-auto text-[11px] font-medium text-[#120f0d]/45">kemekem.app / dashboard</span>
        <span className="w-12" />
      </div>

      <div className="landing-preview-body">
        <aside className="hidden w-[148px] shrink-0 border-r border-[#120f0d]/8 bg-[#ebe4d8]/40 p-4 sm:block">
          <p className="landing-display text-[10px] tracking-[0.14em] text-[#120f0d]/40">Kemekem HQ</p>
          <nav className="mt-5 space-y-1.5 text-[11px] font-medium">
            {['Overview', 'Live floor', 'Front desk', 'Finance', 'Branches'].map((item, i) => (
              <div
                key={item}
                className={`rounded-lg px-2.5 py-2 ${
                  i === 0 ? 'bg-[#120f0d] text-[#f7f2ea]' : 'text-[#120f0d]/55'
                }`}
              >
                {item}
              </div>
            ))}
          </nav>
        </aside>

        <div className="min-w-0 flex-1 p-4 sm:p-5">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
            <div>
              <p className="text-[11px] font-semibold uppercase tracking-[0.12em] text-brand-dark">Bole branch</p>
              <h3 className="mt-1 font-display text-lg font-bold tracking-tight text-[#120f0d]">Saturday floor pulse</h3>
            </div>
            <div className="inline-flex items-center gap-2 rounded-full border border-[#120f0d]/10 bg-white px-3 py-1.5 text-[11px] font-medium text-[#120f0d]/70">
              <Building2 size={12} />
              4 branches live
            </div>
          </div>

          <div className="mb-4 grid grid-cols-3 gap-2 sm:gap-3">
            {[
              { label: 'Revenue today', value: '48,200 ETB' },
              { label: 'Bookings', value: '37' },
              { label: 'Queue pressure', value: 'Moderate' },
            ].map((kpi) => (
              <div key={kpi.label} className="rounded-xl border border-[#120f0d]/8 bg-white p-3">
                <p className="text-[10px] font-medium text-[#120f0d]/45">{kpi.label}</p>
                <p className="mt-1 text-[13px] font-bold tabular-nums text-[#120f0d] sm:text-sm">{kpi.value}</p>
              </div>
            ))}
          </div>

          <div className="grid gap-3 lg:grid-cols-[1.1fr_0.9fr]">
            <div className="rounded-xl border border-[#120f0d]/8 bg-white p-3">
              <div className="mb-3 flex items-center justify-between">
                <p className="text-[11px] font-semibold text-[#120f0d]">Walk-in queue</p>
                <Users size={14} className="text-[#120f0d]/35" />
              </div>
              <ul className="space-y-2">
                {QUEUE.map((row) => (
                  <li
                    key={row.name}
                    className="flex items-center justify-between gap-2 rounded-lg bg-[#f7f2ea] px-2.5 py-2 text-[11px]"
                  >
                    <div className="min-w-0">
                      <p className="truncate font-semibold text-[#120f0d]">{row.name}</p>
                      <p className="truncate text-[#120f0d]/50">{row.service}</p>
                    </div>
                    <span
                      className={`shrink-0 rounded-full px-2 py-0.5 text-[10px] font-semibold ${
                        row.status === 'In chair'
                          ? 'bg-brand/20 text-brand-dark'
                          : 'bg-[#120f0d]/8 text-[#120f0d]/60'
                      }`}
                    >
                      {row.wait}
                    </span>
                  </li>
                ))}
              </ul>
            </div>

            <div className="rounded-xl border border-[#120f0d]/8 bg-white p-3">
              <div className="mb-3 flex items-center justify-between">
                <p className="text-[11px] font-semibold text-[#120f0d]">Chair map</p>
                <Scissors size={14} className="text-[#120f0d]/35" />
              </div>
              <ul className="grid grid-cols-2 gap-2">
                {CHAIRS.map((chair) => (
                  <li key={chair.label} className="rounded-lg border border-[#120f0d]/6 bg-[#f7f2ea] p-2.5">
                    <p className="text-[10px] font-medium text-[#120f0d]/45">{chair.label}</p>
                    <p className="mt-0.5 text-[11px] font-semibold text-[#120f0d]">{chair.barber}</p>
                    <p className="mt-1 inline-flex items-center gap-1 text-[10px] text-[#120f0d]/55">
                      <Circle
                        size={6}
                        className={
                          chair.state === 'busy'
                            ? 'fill-brand text-brand'
                            : chair.state === 'free'
                              ? 'fill-emerald-500 text-emerald-500'
                              : 'fill-[#120f0d]/20 text-[#120f0d]/20'
                        }
                      />
                      {chair.state === 'busy' ? 'In service' : chair.state === 'free' ? 'Open' : 'Closed'}
                    </p>
                  </li>
                ))}
              </ul>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
