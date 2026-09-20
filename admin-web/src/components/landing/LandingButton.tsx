'use client';

import Link from 'next/link';
import { useState, type ReactNode, type MouseEvent } from 'react';
import { motion } from 'framer-motion';

export function LandingButton({
  href,
  children,
  variant = 'ghost-dark',
  className = '',
}: {
  href: string;
  children: ReactNode;
  variant?: 'gold' | 'ghost' | 'ghost-dark';
  className?: string;
}) {
  const [position, setPosition] = useState({ x: 0, y: 0 });

  const handleMouseMove = (e: MouseEvent<HTMLAnchorElement>) => {
    const { clientX, clientY, currentTarget } = e;
    const { left, top, width, height } = currentTarget.getBoundingClientRect();
    setPosition({
      x: (clientX - (left + width / 2)) * 0.18,
      y: (clientY - (top + height / 2)) * 0.18,
    });
  };

  const variantClass =
    variant === 'gold' ? 'landing-btn-gold' : variant === 'ghost' ? 'landing-btn-ghost' : 'landing-btn-ghost-dark';

  return (
    <Link
      href={href}
      className={`landing-btn ${variantClass} ${className}`}
      onMouseMove={handleMouseMove}
      onMouseLeave={() => setPosition({ x: 0, y: 0 })}
    >
      <motion.span
        animate={{ x: position.x, y: position.y }}
        transition={{ type: 'spring', stiffness: 350, damping: 22 }}
        className="flex items-center gap-2"
      >
        {children}
      </motion.span>
    </Link>
  );
}
