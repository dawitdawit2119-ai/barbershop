'use client';

import { useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { ChevronDown } from 'lucide-react';
import { fadeUp, stagger } from '@/components/landing/motion';

const FAQS = [
  {
    q: 'Can I book online or do I have to walk in?',
    a: 'Both. Book a time slot from your phone, or join the digital queue when you arrive. Either way, you see your wait time and position.',
  },
  {
    q: 'What payment methods do you accept?',
    a: 'Telebirr, cash, card, and Chapa. You can also split a bill between cash and mobile money at checkout.',
  },
  {
    q: 'Will my barber remember my usual cut?',
    a: 'Yes. Kemekem saves your guard sizes, fade style, neckline preference, and photos from past visits — so every return feels consistent.',
  },
  {
    q: 'I own multiple shops — can I manage them all?',
    a: 'Absolutely. Switch between branches from one dashboard. See revenue, bookings, chair use, and staff for each location.',
  },
  {
    q: 'How do barbers track their earnings?',
    a: 'When a service is completed, the barber app shows updated daily earnings based on the shop\'s commission or salary setup.',
  },
  {
    q: 'How do I get started as a shop owner?',
    a: 'Sign in to the owner dashboard to set up your branches, barbers, and services. Contact Kemekem if you want help onboarding your team.',
  },
];

function FaqItem({ q, a, open, onToggle }: { q: string; a: string; open: boolean; onToggle: () => void }) {
  return (
    <div className="border-b border-stone-100 last:border-0">
      <button
        type="button"
        onClick={onToggle}
        className="flex w-full items-center justify-between gap-4 py-5 text-left"
        aria-expanded={open}
      >
        <span className="font-medium text-stone-900 md:text-[17px]">{q}</span>
        <motion.span animate={{ rotate: open ? 180 : 0 }} transition={{ duration: 0.3 }}>
          <ChevronDown size={18} className="shrink-0 text-stone-400" />
        </motion.span>
      </button>
      <AnimatePresence initial={false}>
        {open && (
          <motion.div
            initial={{ height: 0, opacity: 0 }}
            animate={{ height: 'auto', opacity: 1 }}
            exit={{ height: 0, opacity: 0 }}
            transition={{ duration: 0.35, ease: [0.16, 1, 0.3, 1] }}
            className="overflow-hidden"
          >
            <p className="pb-5 text-sm leading-relaxed text-stone-600 md:text-[15px]">{a}</p>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}

export function FaqSection() {
  const [openIndex, setOpenIndex] = useState<number | null>(0);

  return (
    <section id="faq" className="bg-page py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <div className="grid gap-12 lg:grid-cols-[0.38fr_0.62fr] lg:gap-20">
          <motion.div
            initial="hidden"
            whileInView="visible"
            viewport={{ once: true, margin: '-60px' }}
            variants={stagger}
            className="lg:sticky lg:top-32 lg:self-start"
          >
            <motion.h2 variants={fadeUp} custom={0} className="landing-section-title">
              Common questions
            </motion.h2>
            <motion.p variants={fadeUp} custom={1} className="landing-body mt-6">
              Everything you might want to know before your first visit or signing up your shop.
            </motion.p>
          </motion.div>

          <motion.div
            initial="hidden"
            whileInView="visible"
            viewport={{ once: true, margin: '-40px' }}
            variants={fadeUp}
            custom={0}
            className="landing-card px-6 md:px-8"
          >
            {FAQS.map((faq, i) => (
              <FaqItem
                key={faq.q}
                q={faq.q}
                a={faq.a}
                open={openIndex === i}
                onToggle={() => setOpenIndex(openIndex === i ? null : i)}
              />
            ))}
          </motion.div>
        </div>
      </div>
    </section>
  );
}
