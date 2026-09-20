'use client';

import { motion } from 'framer-motion';
import { fadeUp, stagger } from '@/components/landing/motion';

const STEPS = [
  {
    num: '01',
    title: 'Book or walk in',
    detail: 'Pick a time on your phone or join the queue when you arrive. You always know your place and how long to wait.',
    outcome: 'No more guessing in the lobby',
  },
  {
    num: '02',
    title: 'Sit down & relax',
    detail: 'Your barber sees your saved style notes before you sit. Fade, guard size, neckline — all remembered from last time.',
    outcome: 'Consistent cuts, every visit',
  },
  {
    num: '03',
    title: 'Pay your way',
    detail: 'Telebirr, cash, or card — checkout at the chair takes seconds. Tips and receipts handled in one step.',
    outcome: 'Fast, flexible payment',
  },
  {
    num: '04',
    title: 'Come back anytime',
    detail: 'Your haircut history stays on file. Rebook in a tap, or let the shop reach out when it is time for a trim.',
    outcome: 'Your look, always on record',
  },
];

export function OperationsFlow() {
  return (
    <section id="workflow" className="relative bg-surface-muted py-24 md:py-32">
      <div className="gold-line absolute inset-x-0 top-0" />
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-60px' }}
          variants={stagger}
          className="grid gap-12 lg:grid-cols-[0.38fr_0.62fr] lg:gap-20"
        >
          <div className="lg:sticky lg:top-32 lg:self-start">
            <motion.h2 variants={fadeUp} custom={0} className="landing-section-title">
              Your visit, start to finish
            </motion.h2>
            <motion.p variants={fadeUp} custom={1} className="landing-body mt-6">
              Whether you are booking from home or walking in off the street, Kemekem keeps every step simple — for
              you and for the shop.
            </motion.p>
          </div>

          <div className="relative space-y-0">
            <div className="absolute bottom-4 left-[1.65rem] top-4 w-px bg-gradient-to-b from-brand/50 via-brand/15 to-transparent md:left-6" />

            {STEPS.map((step, i) => (
              <motion.div
                key={step.num}
                variants={fadeUp}
                custom={i + 2}
                className="relative grid grid-cols-[3.5rem_1fr] gap-5 pb-12 last:pb-0 md:grid-cols-[4.5rem_1fr] md:gap-8"
              >
                <div className="relative z-10 flex flex-col items-center">
                  <span className="flex h-12 w-12 items-center justify-center rounded-full border border-brand/30 bg-white font-display text-lg text-brand shadow-sm md:h-14 md:w-14 md:text-xl">
                    {step.num}
                  </span>
                </div>

                <div className="landing-card p-6 transition-shadow hover:shadow-md md:p-7">
                  <h3 className="font-display text-2xl uppercase tracking-wide text-stone-900 md:text-[1.65rem]">
                    {step.title}
                  </h3>
                  <p className="mt-3 text-sm leading-relaxed text-stone-600 md:text-[15px]">{step.detail}</p>
                  <p className="mt-4 border-t border-stone-100 pt-4 text-xs font-medium text-brand">{step.outcome}</p>
                </div>
              </motion.div>
            ))}
          </div>
        </motion.div>
      </div>
    </section>
  );
}
