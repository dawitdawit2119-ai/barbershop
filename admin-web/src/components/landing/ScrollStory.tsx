'use client';

import { useRef, useState, useEffect } from 'react';
import { motion, useScroll, useTransform, useSpring, type MotionValue } from 'framer-motion';
import { usePrefersReducedMotion } from '@/hooks/usePrefersReducedMotion';

const STAGES = [
  {
    title: 'Find a shop',
    copy: 'See nearby Kemekem locations, open hours, and how many chairs are free before you leave home.',
    visual: 'map' as const,
  },
  {
    title: 'Know your wait',
    copy: 'Join the queue from your phone or at the door. Your position updates so the lobby stays calm.',
    visual: 'floor' as const,
  },
  {
    title: 'Pay & go',
    copy: 'Telebirr, cash, or card — checkout at the chair is quick, with tips and receipt included.',
    visual: 'payment' as const,
  },
  {
    title: 'Owner overview',
    copy: 'Shop owners see revenue, bookings, and chair use across every location from one dashboard.',
    visual: 'erp' as const,
  },
];

function StageVisual({ type }: { type: (typeof STAGES)[number]['visual'] }) {
  const base = 'landing-preview-shell h-full min-h-[280px]';

  if (type === 'map') {
    return (
      <div className={base}>
        <div className="landing-preview-chrome">
          <span className="h-2.5 w-2.5 rounded-full bg-red-400" />
          <span className="h-2.5 w-2.5 rounded-full bg-yellow-400" />
          <span className="h-2.5 w-2.5 rounded-full bg-green-400" />
          <span className="ml-2 text-[11px] text-stone-500">Nearby shops</span>
        </div>
        <div className="landing-preview-body space-y-3">
          {['Kemekem Bole · 0.8 km', 'Kazanchis · 1.2 km', 'Sarbet · 2.1 km'].map((b) => (
            <div key={b} className="rounded-xl border border-brand/20 bg-brand/5 px-4 py-3 text-sm text-stone-800">
              {b}
              <span className="ml-2 text-xs text-brand">3 chairs open</span>
            </div>
          ))}
        </div>
      </div>
    );
  }

  if (type === 'floor') {
    return (
      <div className={base}>
        <div className="landing-preview-chrome">
          <span className="text-[11px] font-semibold text-brand">Bole · Live queue</span>
          <span className="ml-auto flex items-center gap-1.5 text-[10px] text-emerald-600">
            <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-emerald-500" />
            Updated
          </span>
        </div>
        <div className="landing-preview-body">
          <div className="grid grid-cols-3 gap-2">
            {['In chair', 'Open', 'Waiting'].map((c, i) => (
              <div
                key={c}
                className={`rounded-lg px-3 py-4 text-center text-xs font-semibold ${
                  i === 0 ? 'bg-brand text-white' : i === 2 ? 'bg-amber-50 text-amber-800' : 'bg-stone-100 text-stone-700'
                }`}
              >
                {c}
              </div>
            ))}
          </div>
          <div className="mt-4 rounded-lg border border-stone-100 bg-stone-50 p-3">
            <p className="text-xs text-stone-500">Estimated wait</p>
            <div className="mt-2 h-2 overflow-hidden rounded-full bg-stone-200">
              <div className="h-full w-[72%] rounded-full bg-brand" />
            </div>
          </div>
        </div>
      </div>
    );
  }

  if (type === 'payment') {
    return (
      <div className={base}>
        <div className="landing-preview-chrome">
          <span className="text-[11px] font-semibold text-brand">Checkout</span>
        </div>
        <div className="landing-preview-body space-y-2">
          {[
            { name: 'Samuel T.', amount: '200 ETB', status: 'Paid' },
            { name: 'Daniel K.', amount: '350 ETB', status: 'Confirming' },
            { name: 'Abel M.', amount: '150 ETB', status: 'Paid' },
          ].map((row) => (
            <div
              key={row.name}
              className="flex items-center justify-between rounded-lg border border-stone-100 bg-stone-50 px-4 py-3"
            >
              <div>
                <p className="text-sm font-medium text-stone-800">{row.name}</p>
                <p className="text-xs text-stone-500">Skin fade + beard</p>
              </div>
              <div className="text-right">
                <p className="text-sm font-semibold text-brand">{row.amount}</p>
                <p className={`text-[10px] font-medium ${row.status === 'Paid' ? 'text-emerald-600' : 'text-amber-600'}`}>
                  {row.status}
                </p>
              </div>
            </div>
          ))}
        </div>
      </div>
    );
  }

  return (
    <div className={base}>
      <div className="landing-preview-chrome">
        <span className="text-[11px] font-semibold text-brand">Shop overview</span>
      </div>
      <div className="landing-preview-body">
        <div className="grid grid-cols-2 gap-2">
          {[
            { label: 'Today\'s revenue', value: '48.2k ETB' },
            { label: 'Bookings', value: '37' },
            { label: 'Stock alerts', value: '3 items' },
            { label: 'Barbers in', value: '8' },
          ].map((kpi) => (
            <div key={kpi.label} className="rounded-lg bg-stone-50 px-3 py-3">
              <p className="text-[10px] uppercase tracking-wider text-stone-400">{kpi.label}</p>
              <p className="mt-1 text-lg font-bold text-stone-900">{kpi.value}</p>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

function useActiveStage(activeIndex: MotionValue<number>) {
  const [active, setActive] = useState(0);
  useEffect(() => {
    return activeIndex.on('change', (v) => setActive(Math.round(v)));
  }, [activeIndex]);
  return active;
}

export function ScrollStory() {
  const containerRef = useRef<HTMLDivElement>(null);
  const reduced = usePrefersReducedMotion();

  const { scrollYProgress } = useScroll({
    target: containerRef,
    offset: ['start start', 'end end'],
  });

  const smoothProgress = useSpring(scrollYProgress, { stiffness: 100, damping: 30 });
  const cardScale = useTransform(smoothProgress, [0, 0.5, 1], [0.88, 1, 0.95]);
  const cardRotateX = useTransform(smoothProgress, [0, 0.5, 1], [12, 0, -4]);
  const cardRotateY = useTransform(smoothProgress, [0, 0.25, 0.5, 0.75, 1], [-8, 0, 4, 0, 6]);
  const clipReveal = useTransform(smoothProgress, [0, 0.15, 0.85, 1], [
    'inset(8% 8% 8% 8% round 24px)',
    'inset(0% 0% 0% 0% round 24px)',
    'inset(0% 0% 0% 0% round 24px)',
    'inset(4% 4% 4% 4% round 24px)',
  ]);

  const activeIndex = useTransform(smoothProgress, (p): number => {
    if (p < 0.25) return 0;
    if (p < 0.5) return 1;
    if (p < 0.75) return 2;
    return 3;
  });

  const active = useActiveStage(activeIndex);

  return (
    <section id="experience" ref={containerRef} className="relative h-[400vh] bg-white">
      <div className="sticky top-0 flex h-[100svh] items-center overflow-hidden">
        <div className="mx-auto grid w-full max-w-7xl items-center gap-10 px-6 md:px-12 lg:grid-cols-[0.4fr_0.6fr] lg:gap-16 lg:px-16">
          <div className="relative z-10">
            <h2 className="landing-section-title">See how Kemekem works</h2>
            <p className="landing-body mt-5">
              Scroll to follow a typical visit — from finding a shop to paying at the chair.
            </p>

            <div className="relative mt-10 min-h-[120px]">
              {STAGES.map((stage, i) => (
                <motion.div
                  key={stage.title}
                  animate={{
                    opacity: active === i ? 1 : 0,
                    y: active === i ? 0 : 16,
                    filter: active === i ? 'blur(0px)' : 'blur(4px)',
                  }}
                  transition={{ duration: 0.45, ease: [0.16, 1, 0.3, 1] }}
                  className={active === i ? 'relative' : 'pointer-events-none absolute inset-x-0 top-0'}
                  aria-hidden={active !== i}
                >
                  <h3 className="font-display text-3xl uppercase tracking-wide text-stone-900 md:text-4xl">
                    {stage.title}
                  </h3>
                  <p className="mt-3 max-w-md text-base leading-relaxed text-stone-600">{stage.copy}</p>
                </motion.div>
              ))}
            </div>

            <div className="mt-8 flex gap-2">
              {STAGES.map((_, i) => (
                <div key={i} className="relative h-1 flex-1 overflow-hidden rounded-full bg-stone-200">
                  <motion.div
                    className="absolute inset-y-0 left-0 bg-brand"
                    animate={{ width: active >= i ? '100%' : '0%' }}
                    transition={{ duration: 0.4, ease: [0.16, 1, 0.3, 1] }}
                  />
                </div>
              ))}
            </div>
          </div>

          <motion.div
            style={
              reduced
                ? undefined
                : {
                    scale: cardScale,
                    rotateX: cardRotateX,
                    rotateY: cardRotateY,
                    clipPath: clipReveal,
                    transformPerspective: 1400,
                  }
            }
            className="relative z-10"
          >
            <div className="pointer-events-none absolute -inset-8 rounded-3xl bg-brand/5 blur-3xl" />
            <div className="relative">
              {STAGES.map((stage, i) => (
                <motion.div
                  key={stage.title}
                  animate={{
                    opacity: active === i ? 1 : 0,
                    scale: active === i ? 1 : 0.96,
                  }}
                  transition={{ duration: 0.5, ease: [0.16, 1, 0.3, 1] }}
                  className={active === i ? 'relative' : 'pointer-events-none absolute inset-0'}
                >
                  <StageVisual type={stage.visual} />
                </motion.div>
              ))}
            </div>
          </motion.div>
        </div>
      </div>
    </section>
  );
}
