'use client';

import { motion } from 'framer-motion';
import { ShieldCheck, Smartphone, UserCheck, ArrowRight } from 'lucide-react';
import Link from 'next/link';

const PATHS = [
  {
    title: 'Shop owners',
    icon: ShieldCheck,
    desc: 'Track revenue across branches, manage staff pay, and keep inventory stocked — without spreadsheets.',
    link: '/login',
    cta: 'Owner login',
  },
  {
    title: 'Barbers',
    icon: UserCheck,
    desc: 'Mark clients arrived, start the cut, and finish checkout in three taps. See your daily earnings instantly.',
    link: '/login',
    cta: 'Barber login',
  },
  {
    title: 'Customers',
    icon: Smartphone,
    desc: 'Book online, join the queue from your phone, and keep your style notes saved for every return visit.',
    link: '/book',
    cta: 'Book a haircut',
  },
];

export function AudiencePaths() {
  return (
    <section className="bg-surface-muted py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <div className="max-w-2xl">
          <h2 className="landing-section-title">Made for everyone in the chair</h2>
          <p className="landing-body mt-6">
            Whether you run the shop, work the floor, or just need a great cut.
          </p>
        </div>

        <div className="mt-14 grid gap-5 md:grid-cols-3">
          {PATHS.map((p, i) => {
            const Icon = p.icon;
            return (
              <motion.div
                key={p.title}
                initial={{ opacity: 0, y: 24 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true }}
                transition={{ duration: 0.5, delay: i * 0.12, ease: [0.16, 1, 0.3, 1] }}
                whileHover={{ y: -4 }}
                className="landing-card group p-8 transition-shadow hover:shadow-md"
              >
                <motion.div
                  whileHover={{ rotate: [0, -6, 6, 0] }}
                  transition={{ duration: 0.5 }}
                  className="flex h-11 w-11 items-center justify-center rounded-xl bg-brand/10 text-brand"
                >
                  <Icon size={22} />
                </motion.div>
                <h3 className="mt-6 font-display text-2xl uppercase tracking-wide text-stone-900">{p.title}</h3>
                <p className="mt-3 text-sm leading-relaxed text-stone-600">{p.desc}</p>
                <Link
                  href={p.link}
                  className="mt-8 inline-flex items-center gap-2 text-sm font-semibold text-brand transition group-hover:gap-3"
                >
                  {p.cta}
                  <ArrowRight size={16} />
                </Link>
              </motion.div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
