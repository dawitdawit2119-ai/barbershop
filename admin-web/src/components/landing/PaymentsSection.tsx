'use client';

import { motion } from 'framer-motion';
import { Banknote, CreditCard, Smartphone, Wallet } from 'lucide-react';
import { fadeUp, stagger } from '@/components/landing/motion';

const METHODS = [
  {
    icon: Smartphone,
    name: 'Telebirr',
    desc: 'Pay from your phone and show confirmation at the desk — quick and familiar.',
  },
  {
    icon: CreditCard,
    name: 'Card & Chapa',
    desc: 'Card payments and online checkout for clients who prefer to pay ahead.',
  },
  {
    icon: Banknote,
    name: 'Cash',
    desc: 'Traditional cash at the chair, with a clear receipt and tip option.',
  },
  {
    icon: Wallet,
    name: 'Split payment',
    desc: 'Mix cash and mobile money on one bill — whatever works for you.',
  },
];

export function PaymentsSection() {
  return (
    <section id="payments" className="bg-white py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-60px' }}
          variants={stagger}
        >
          <motion.h2 variants={fadeUp} custom={0} className="landing-section-title max-w-3xl">
            Pay the way you already do
          </motion.h2>
          <motion.p variants={fadeUp} custom={1} className="landing-body mt-6 max-w-2xl">
            No awkward checkout moments. Kemekem supports the payment methods people in Addis Ababa use every day.
          </motion.p>
        </motion.div>

        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-40px' }}
          variants={stagger}
          className="mt-14 grid gap-4 sm:grid-cols-2"
        >
          {METHODS.map((m, i) => {
            const Icon = m.icon;
            return (
              <motion.div
                key={m.name}
                variants={fadeUp}
                custom={i}
                whileHover={{ y: -3 }}
                className="landing-card flex gap-5 p-6 md:p-7"
              >
                <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-brand/10 text-brand">
                  <Icon size={20} />
                </div>
                <div>
                  <h3 className="font-display text-xl uppercase tracking-wide text-stone-900">{m.name}</h3>
                  <p className="mt-2 text-sm leading-relaxed text-stone-600">{m.desc}</p>
                </div>
              </motion.div>
            );
          })}
        </motion.div>
      </div>
    </section>
  );
}
