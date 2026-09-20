'use client';

import { useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { CalendarClock, CreditCard, LayoutDashboard } from 'lucide-react';
import { fadeUp, stagger } from '@/components/landing/motion';

const TABS = [
  {
    id: 'command',
    label: 'Owner dashboard',
    icon: LayoutDashboard,
    title: 'Revenue, bookings, and chair use across every location — in one view.',
    points: ['Switch between branches instantly', 'See when the waiting room fills up', 'Daily and weekly reports ready to go'],
  },
  {
    id: 'desk',
    label: 'Front desk',
    icon: CalendarClock,
    title: 'Check people in, start services, and take payment without leaving the counter.',
    points: ['Walk-in check-in in two taps', 'Confirm Telebirr payments on the spot', 'Checkout with full service history'],
  },
  {
    id: 'customer',
    label: 'Customer app',
    icon: CreditCard,
    title: 'Book a slot, join the queue, and keep your style notes — all from your phone.',
    points: ['Find the nearest open chair', 'Book in under a minute', 'Your haircut history always saved'],
  },
] as const;

type TabId = (typeof TABS)[number]['id'];

function PanelVisual({ tab }: { tab: TabId }) {
  if (tab === 'command') {
    return (
      <div className="space-y-3 p-5">
        <div className="grid grid-cols-3 gap-2">
          {['48.2k ETB', '37 bookings', '3 waiting'].map((v) => (
            <div key={v} className="rounded-lg bg-stone-50 px-3 py-2.5 text-xs font-semibold text-stone-800">
              {v}
            </div>
          ))}
        </div>
        <div className="rounded-xl border border-stone-100 bg-stone-50 p-4">
          <p className="text-[11px] font-semibold text-brand">Bole · Kazanchis · Sarbet · Piassa</p>
          <div className="mt-3 grid h-28 grid-cols-4 gap-1.5">
            {Array.from({ length: 8 }).map((_, i) => (
              <div
                key={i}
                className={`rounded-md ${i < 5 ? 'bg-brand/25' : i === 5 ? 'bg-amber-100' : 'bg-stone-200'}`}
              />
            ))}
          </div>
        </div>
      </div>
    );
  }

  if (tab === 'desk') {
    return (
      <div className="space-y-2 p-5">
        {['Check in Samuel · Skin fade', 'Confirm Telebirr · 200 ETB', 'Start service · Chair 2'].map((step, i) => (
          <div
            key={step}
            className={`rounded-xl px-4 py-3 text-sm font-medium ${
              i === 2 ? 'bg-brand text-white' : 'bg-stone-50 text-stone-700'
            }`}
          >
            {step}
          </div>
        ))}
      </div>
    );
  }

  return (
    <div className="flex items-center justify-center p-8">
      <div className="w-[220px] rounded-[1.75rem] border border-stone-200 bg-stone-900 p-3 shadow-float">
        <div className="rounded-[1.25rem] bg-white p-4 text-stone-900">
          <p className="text-[10px] font-semibold uppercase tracking-wide text-stone-400">Nearby</p>
          <p className="mt-2 text-sm font-bold">Kemekem Bole</p>
          <p className="text-[11px] text-stone-500">0.8 km · 3 chairs open</p>
          <div className="mt-3 h-16 rounded-lg bg-stone-100" />
          <div className="mt-3 rounded-full bg-brand py-2.5 text-center text-[11px] font-semibold text-white">
            Book next slot
          </div>
        </div>
      </div>
    </div>
  );
}

export function ProductShowcase() {
  const [active, setActive] = useState<TabId>('command');
  const current = TABS.find((t) => t.id === active)!;

  return (
    <section id="platform" className="bg-white py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-80px' }}
          variants={stagger}
          className="max-w-3xl"
        >
          <motion.h2 variants={fadeUp} custom={0} className="landing-section-title">
            One platform, three views
          </motion.h2>
          <motion.p variants={fadeUp} custom={1} className="landing-body mt-6">
            Customers book on their phone. Barbers work from a simple app. Owners run everything from the web dashboard.
          </motion.p>
        </motion.div>

        <div className="mt-14 grid gap-8 lg:grid-cols-[0.42fr_0.58fr] lg:gap-12">
          <div className="flex flex-col gap-2">
            {TABS.map((tab) => {
              const Icon = tab.icon;
              const selected = active === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setActive(tab.id)}
                  className={`relative overflow-hidden rounded-xl border px-5 py-4 text-left transition-all duration-300 ${
                    selected
                      ? 'border-brand/30 bg-brand/5 shadow-sm'
                      : 'border-stone-200 bg-white hover:border-stone-300 hover:bg-stone-50'
                  }`}
                >
                  {selected && (
                    <motion.span
                      layoutId="showcase-tab-glow"
                      className="pointer-events-none absolute inset-0 bg-gradient-to-r from-brand/5 to-transparent"
                      transition={{ type: 'spring', stiffness: 320, damping: 32 }}
                    />
                  )}
                  <span className="relative inline-flex items-center gap-2.5 text-sm font-semibold text-stone-800">
                    <motion.span animate={selected ? { rotate: [0, -8, 0], scale: [1, 1.1, 1] } : {}} transition={{ duration: 0.4 }}>
                      <Icon size={16} className={selected ? 'text-brand' : 'text-stone-400'} />
                    </motion.span>
                    {tab.label}
                  </span>
                  {selected && (
                    <motion.p
                      initial={{ opacity: 0, height: 0 }}
                      animate={{ opacity: 1, height: 'auto' }}
                      className="mt-2 text-sm leading-relaxed text-stone-600"
                    >
                      {tab.title}
                    </motion.p>
                  )}
                </button>
              );
            })}

            <ul className="mt-4 space-y-2 px-1">
              {current.points.map((point) => (
                <li key={point} className="flex gap-2.5 text-sm text-stone-500">
                  <span className="mt-2.5 h-px w-4 shrink-0 bg-brand/70" aria-hidden />
                  {point}
                </li>
              ))}
            </ul>
          </div>

          <motion.div layout className="landing-preview-shell relative min-h-[320px]">
            <AnimatePresence mode="wait">
              <motion.div
                key={active}
                initial={{ opacity: 0, clipPath: 'inset(0 100% 0 0 round 16px)' }}
                animate={{ opacity: 1, clipPath: 'inset(0 0% 0 0 round 16px)' }}
                exit={{ opacity: 0, clipPath: 'inset(0 0 0 100% round 16px)' }}
                transition={{ duration: 0.55, ease: [0.16, 1, 0.3, 1] }}
              >
                <PanelVisual tab={active} />
              </motion.div>
            </AnimatePresence>
          </motion.div>
        </div>
      </div>
    </section>
  );
}
