'use client';

import { motion } from 'framer-motion';
import { ArrowRight, MapPin, Smartphone } from 'lucide-react';
import { DynamicHeadline } from '@/components/landing/DynamicHeadline';
import { InteractiveCanvas } from '@/components/landing/InteractiveCanvas';
import { MagneticButton } from '@/components/landing/MagneticButton';
import { fadeUp, stagger } from '@/components/landing/motion';

const CAPABILITIES = [
  'Multi-branch command center',
  'Leul Verifier & Chapa payments',
  'Walk-in queue + scheduled booking',
  'Barber, customer & admin apps',
];

export function PlatformHero() {
  return (
    <section id="hero" className="relative overflow-hidden bg-[#120f0d] pt-28 pb-16 md:pt-36 md:pb-24">
      <InteractiveCanvas />

      <div className="relative mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div initial="hidden" animate="visible" variants={stagger} className="max-w-3xl">
          <motion.p
            variants={fadeUp}
            custom={0}
            className="inline-flex items-center gap-2 rounded-full border border-amber-500/30 bg-amber-500/10 px-4 py-1.5 text-[13px] font-semibold text-amber-400"
          >
            <MapPin size={14} className="text-amber-400" />
            Built for multi-chair barbershops in Addis Ababa
          </motion.p>

          <motion.div variants={fadeUp} custom={1} className="mt-6">
            <DynamicHeadline className="text-white" />
          </motion.div>

          <motion.p variants={fadeUp} custom={2} className="landing-body mt-6 max-w-xl text-[17px] text-gray-300 md:text-[18px]">
            Kemekem connects booking, live floor control, payments, staff payouts, and back-office ERP — so your
            team can run multiple branches without spreadsheets or guesswork.
          </motion.p>

          <motion.div variants={fadeUp} custom={3} className="mt-10 flex flex-wrap items-center gap-4">
            <MagneticButton href="/login" variant="gold">
              Open Command Center
              <ArrowRight size={16} />
            </MagneticButton>
            <MagneticButton href="/book" variant="ghost">
              Book as Customer
            </MagneticButton>
          </motion.div>

          <motion.ul variants={fadeUp} custom={4} className="mt-10 grid gap-2 sm:grid-cols-2">
            {CAPABILITIES.map((item) => (
              <motion.li
                key={item}
                whileHover={{ x: 4 }}
                transition={{ type: 'spring', stiffness: 400, damping: 24 }}
                className="flex items-start gap-2.5 text-[14px] text-gray-300"
              >
                <span className="mt-2 h-1.5 w-4 shrink-0 rounded-full bg-amber-500" aria-hidden />
                {item}
              </motion.li>
            ))}
          </motion.ul>

          <motion.div
            variants={fadeUp}
            custom={5}
            className="mt-10 inline-flex items-center gap-3 rounded-full border border-white/15 bg-white/5 px-4 py-2.5 text-[12px] font-medium text-gray-300 backdrop-blur-md"
          >
            <motion.span animate={{ rotate: [0, -8, 8, 0] }} transition={{ duration: 4, repeat: Infinity }}>
              <Smartphone size={14} className="text-amber-400" />
            </motion.span>
            Customer, barber, and admin experiences — one unified platform
          </motion.div>
        </motion.div>
      </div>
    </section>
  );
}
