'use client';

import { motion } from 'framer-motion';
import { fadeUp, stagger } from '@/components/landing/motion';

const QUOTES = [
  {
    quote:
      'I used to call each branch for numbers every morning. Now I open the dashboard and see revenue, the queue, and open chairs — all in one place.',
    name: 'Tewodros A.',
    role: 'Shop owner',
    branch: '4 locations in Addis',
  },
  {
    quote:
      'Three taps — arrived, start, done. My earnings for the day are right there. No more confusion about commissions.',
    name: 'Dawit M.',
    role: 'Barber',
    branch: 'Kemekem Bole',
  },
  {
    quote:
      'I book from my phone, see how long the wait is, and my fade notes are saved. Every visit feels like they remember me.',
    name: 'Samuel A.',
    role: 'Regular client',
    branch: 'Books every 6 weeks',
  },
];

export function TestimonialsSection() {
  return (
    <section className="bg-white py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-60px' }}
          variants={stagger}
          className="max-w-2xl"
        >
          <motion.h2 variants={fadeUp} custom={0} className="landing-section-title">
            Trusted on the floor
          </motion.h2>
          <motion.p variants={fadeUp} custom={1} className="landing-body mt-6">
            Owners, barbers, and clients who use Kemekem every day.
          </motion.p>
        </motion.div>

        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-40px' }}
          variants={stagger}
          className="mt-14 grid gap-6 lg:grid-cols-[1.15fr_0.85fr_0.85fr]"
        >
          {QUOTES.map((t, i) => (
            <motion.blockquote
              key={t.name}
              variants={fadeUp}
              custom={i}
              className={`landing-card flex flex-col justify-between p-7 md:p-8 ${i === 0 ? 'lg:min-h-[260px]' : ''}`}
            >
              <p className={`leading-relaxed text-stone-600 ${i === 0 ? 'text-lg md:text-xl' : 'text-base'}`}>
                &ldquo;{t.quote}&rdquo;
              </p>
              <footer className="mt-8 border-t border-stone-100 pt-5">
                <cite className="not-italic">
                  <p className="font-semibold text-stone-900">{t.name}</p>
                  <p className="mt-0.5 text-sm text-stone-500">
                    {t.role} · {t.branch}
                  </p>
                </cite>
              </footer>
            </motion.blockquote>
          ))}
        </motion.div>
      </div>
    </section>
  );
}
