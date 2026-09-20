'use client';

import { DashboardPreview } from '@/components/landing/DashboardPreview';
import { useScrollSection } from '@/hooks/useScrollSection';
import { usePrefersReducedMotion } from '@/hooks/usePrefersReducedMotion';
import { motion } from 'framer-motion';

const STAGES = [
  {
    pct: 0,
    title: 'Map discovery',
    copy: 'Customers find branches, open hours, and open chairs across Addis Ababa.',
  },
  {
    pct: 0.25,
    title: 'Live floor control',
    copy: 'Queue pressure and chair map update in real time for every branch.',
  },
  {
    pct: 0.5,
    title: 'Payment verify',
    copy: 'Telebirr and bank deposits reviewed from the front desk in seconds.',
  },
  {
    pct: 0.75,
    title: 'ERP command center',
    copy: 'Finance, inventory, procurement, and staff roles — one operating system.',
  },
];

export function ScrollShowcase() {
  const { containerRef, progress } = useScrollSection();
  const reduced = usePrefersReducedMotion();

  const activeIndex = STAGES.reduce(
    (acc, stage, i) => (progress >= stage.pct ? i : acc),
    0,
  );
  const scale = reduced ? 1 : 0.92 + progress * 0.1;
  const rotateY = reduced ? 0 : -6 + progress * 6;
  const rotateX = reduced ? 0 : 4 - progress * 4;

  return (
    <section
      id="experience"
      ref={containerRef}
      className="relative bg-[#120f0d] py-16 md:py-24"
    >
      <div className="mx-auto grid w-full max-w-7xl items-center gap-10 px-6 md:px-12 lg:grid-cols-[minmax(0,0.42fr)_minmax(0,0.58fr)] lg:gap-14 lg:px-16">
        <div className="relative z-10">
          <p className="text-[13px] font-semibold uppercase tracking-[0.14em] text-amber-400">
            Interactive Platform Showcase
          </p>

          <div className="mt-6 min-h-[140px]">
            {STAGES.map((item, i) => {
              const visible = i === activeIndex;
              return (
                <motion.div
                  key={item.title}
                  initial={false}
                  animate={{
                    opacity: visible ? 1 : 0,
                    y: visible ? 0 : 16,
                    filter: visible ? 'blur(0px)' : 'blur(6px)',
                  }}
                  transition={{ duration: 0.4, ease: [0.16, 1, 0.3, 1] }}
                  className={visible ? 'relative' : 'pointer-events-none absolute inset-x-0 top-6'}
                  aria-hidden={!visible}
                >
                  <h2 className="landing-section-title text-[#f7f2ea] text-3xl font-black">
                    {item.title}
                  </h2>
                  <p className="mt-3 max-w-md text-base leading-relaxed text-gray-400">
                    {item.copy}
                  </p>
                </motion.div>
              );
            })}
          </div>

          <div className="mt-8 flex items-center gap-3">
            {STAGES.map((item, i) => (
              <span
                key={item.title}
                className="h-1.5 flex-1 rounded-full transition-all duration-500"
                style={{
                  background:
                    i <= activeIndex
                      ? '#D4AF37'
                      : 'rgba(255,255,255,0.15)',
                }}
              />
            ))}
          </div>
          <p className="mt-3 text-[12px] tabular-nums text-gray-500">
            {Math.round(progress * 100)}% active walkthrough
          </p>
        </div>

        <div
          className="relative z-10"
          style={{
            transform: reduced
              ? undefined
              : `perspective(1200px) scale(${scale}) rotateY(${rotateY}deg) rotateX(${rotateX}deg)`,
            transformOrigin: 'center center',
          }}
        >
          <div className="pointer-events-none absolute -inset-6 rounded-3xl bg-amber-500/10 blur-3xl" />
          <DashboardPreview />
        </div>
      </div>
    </section>
  );
}
