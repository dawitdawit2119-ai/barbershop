'use client';

import { useRef, useState } from 'react';
import { motion } from 'framer-motion';
import { usePrefersReducedMotion } from '@/hooks/usePrefersReducedMotion';

const HEADLINE_WORDS = [
  { text: 'THE', accent: false },
  { text: 'MODERN', accent: false },
  { text: 'WAY', accent: false },
  { text: 'TO', accent: false },
  { text: 'RUN', accent: true },
  { text: 'YOUR', accent: false },
  { text: 'BARBERSHOP', accent: true },
];

export function DynamicHeadline({ className = '' }: { className?: string }) {
  const reduced = usePrefersReducedMotion();
  const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);
  const containerRef = useRef<HTMLHeadingElement>(null);

  return (
    <h1
      ref={containerRef}
      className={`landing-display relative select-none text-left text-[clamp(3rem,8vw,6.5rem)] uppercase text-stone-900 ${className}`}
    >
      <div className="flex flex-wrap items-baseline gap-x-[0.18em] gap-y-[0.05em]">
        {HEADLINE_WORDS.map((wordObj, i) => {
          const isHovered = hoveredIdx === i;
          return (
            <motion.span
              key={wordObj.text}
              onMouseEnter={() => setHoveredIdx(i)}
              onMouseLeave={() => setHoveredIdx(null)}
              initial={reduced ? false : { opacity: 0, y: 50, skewX: -8 }}
              animate={{ opacity: 1, y: 0, skewX: 0 }}
              transition={{ duration: 0.7, delay: i * 0.07, ease: [0.16, 1, 0.3, 1] }}
              whileHover={
                reduced
                  ? undefined
                  : {
                      scale: 1.06,
                      y: -4,
                      letterSpacing: '0.06em',
                      transition: { type: 'spring', stiffness: 500, damping: 22 },
                    }
              }
              className={`relative inline-block cursor-default transition-colors duration-300 ${
                wordObj.accent ? 'text-brand' : 'text-stone-900'
              }`}
            >
              {wordObj.text}
              {isHovered && !reduced && (
                <motion.span
                  layoutId="typography-underline"
                  className="absolute -bottom-1 left-0 right-0 h-0.5 bg-brand"
                  transition={{ type: 'spring', stiffness: 400, damping: 30 }}
                />
              )}
            </motion.span>
          );
        })}
      </div>
    </h1>
  );
}
