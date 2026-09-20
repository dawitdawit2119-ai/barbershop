'use client';

import { motion } from 'framer-motion';
import { ArrowRight } from 'lucide-react';
import { MagneticButton } from '@/components/landing/MagneticButton';
import { fadeUp, stagger } from '@/components/landing/motion';

export function FinalCta() {
  return (
    <section className="relative overflow-hidden bg-brand py-24 md:py-32">
      <div className="pointer-events-none absolute inset-0 opacity-20">
        <div
          className="h-full w-full"
          style={{
            backgroundImage: 'radial-gradient(circle at 30% 50%, white 0%, transparent 50%)',
          }}
        />
      </div>

      <div className="relative mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-60px' }}
          variants={stagger}
          className="mx-auto max-w-3xl text-center"
        >
          <motion.h2 variants={fadeUp} custom={0} className="landing-section-title text-white">
            Ready for your next cut?
          </motion.h2>
          <motion.p variants={fadeUp} custom={1} className="mx-auto mt-6 max-w-xl text-lg text-white/85">
            Book online in under a minute, or sign in to run your shop with Kemekem.
          </motion.p>

          <motion.div variants={fadeUp} custom={2} className="mt-10 flex flex-wrap items-center justify-center gap-4">
            <MagneticButton href="/book" variant="ghost" className="!border-white/30 !bg-white !text-brand hover:!text-brand-dark">
              Book a haircut
              <ArrowRight size={16} />
            </MagneticButton>
            <MagneticButton
              href="/login"
              variant="ghost"
              className="!border-white/40 !bg-transparent !text-white hover:!bg-white/10"
            >
              Shop owner login
            </MagneticButton>
          </motion.div>
        </motion.div>
      </div>
    </section>
  );
}
