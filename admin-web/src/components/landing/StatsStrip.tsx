'use client';

import { motion } from 'framer-motion';

const STATS = [
  { value: '4 Locations', label: 'Across Addis Ababa' },
  { value: '< 1 min', label: 'Average booking time' },
  { value: '40,500 ETB', label: 'Daily shop revenue tracked' },
  { value: '4.95 ★', label: 'Average client rating' },
];

export function StatsStrip() {
  return (
    <section className="relative border-y border-stone-200 bg-white py-14">
      <div className="gold-line absolute inset-x-0 top-0" />
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <div className="grid grid-cols-2 gap-10 lg:grid-cols-4">
          {STATS.map((s, i) => (
            <motion.div
              key={s.label}
              initial={{ opacity: 0, y: 16 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ duration: 0.45, delay: i * 0.08, ease: [0.16, 1, 0.3, 1] }}
            >
              <p className="font-display text-3xl tracking-wide text-brand md:text-4xl">{s.value}</p>
              <p className="mt-2 text-xs font-medium uppercase tracking-wider text-stone-500">{s.label}</p>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
