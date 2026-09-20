'use client';

import { motion } from 'framer-motion';
import type { ReactNode } from 'react';
import { usePrefersReducedMotion } from '@/hooks/usePrefersReducedMotion';

export function RevealSection({
  children,
  className = '',
  id,
  variant = 'curtain',
}: {
  children: ReactNode;
  className?: string;
  id?: string;
  variant?: 'curtain' | 'wipe' | 'fade';
}) {
  const reduced = usePrefersReducedMotion();

  if (reduced) {
    return (
      <div id={id} className={className}>
        {children}
      </div>
    );
  }

  const variants = {
    curtain: {
      initial: { clipPath: 'polygon(0% 0%, 100% 0%, 100% 0%, 0% 0%)', opacity: 0.2 },
      whileInView: { clipPath: 'polygon(0% 0%, 100% 0%, 100% 100%, 0% 100%)', opacity: 1 },
    },
    wipe: {
      initial: { clipPath: 'inset(0 100% 0 0)', opacity: 0.3 },
      whileInView: { clipPath: 'inset(0 0% 0 0)', opacity: 1 },
    },
    fade: {
      initial: { opacity: 0, y: 50 },
      whileInView: { opacity: 1, y: 0 },
    },
  };

  const currentVariant = variants[variant] || variants.curtain;

  return (
    <motion.div
      id={id}
      className={`relative overflow-hidden ${className}`}
      initial={currentVariant.initial}
      whileInView={currentVariant.whileInView}
      viewport={{ once: true, margin: '-60px' }}
      transition={{ duration: 0.9, ease: [0.16, 1, 0.3, 1] }}
    >
      {children}
    </motion.div>
  );
}
