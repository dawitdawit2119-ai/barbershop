'use client';

import Link from 'next/link';
import { useState, type ReactNode, type MouseEvent } from 'react';
import { motion } from 'framer-motion';

export function MagneticButton({
  href,
  children,
  variant = 'gold',
  className = '',
  onClick,
}: {
  href?: string;
  children: ReactNode;
  variant?: 'gold' | 'ghost' | 'outline';
  className?: string;
  onClick?: () => void;
}) {
  const [position, setPosition] = useState({ x: 0, y: 0 });
  const [mousePos, setMousePos] = useState({ x: 0, y: 0 });
  const [isHovered, setIsHovered] = useState(false);

  const handleMouseMove = (e: MouseEvent<HTMLElement>) => {
    const { clientX, clientY, currentTarget } = e;
    const { left, top, width, height } = currentTarget.getBoundingClientRect();
    const x = clientX - (left + width / 2);
    const y = clientY - (top + height / 2);
    setPosition({ x: x * 0.22, y: y * 0.22 });
    setMousePos({ x: clientX - left, y: clientY - top });
  };

  const handleMouseLeave = () => {
    setPosition({ x: 0, y: 0 });
    setIsHovered(false);
  };

  const variantClass =
    variant === 'gold'
      ? 'landing-btn-gold'
      : variant === 'ghost'
        ? 'landing-btn-ghost'
        : 'landing-btn-ghost-dark';

  const baseClasses = `landing-btn ${variantClass} ${className}`;

  const content = (
    <motion.span
      animate={{ x: position.x, y: position.y }}
      transition={{ type: 'spring', stiffness: 350, damping: 20 }}
      className="relative z-10 flex items-center gap-2"
    >
      {children}
    </motion.span>
  );

  const glowOverlay = isHovered && variant === 'gold' && (
    <motion.span
      className="pointer-events-none absolute -inset-px rounded-full opacity-70"
      style={{
        background: `radial-gradient(100px circle at ${mousePos.x}px ${mousePos.y}px, rgba(255, 232, 150, 0.5), transparent 70%)`,
      }}
    />
  );

  if (href) {
    return (
      <Link
        href={href}
        className={baseClasses}
        onMouseMove={handleMouseMove}
        onMouseEnter={() => setIsHovered(true)}
        onMouseLeave={handleMouseLeave}
      >
        {glowOverlay}
        {content}
      </Link>
    );
  }

  return (
    <motion.button
      type="button"
      whileTap={{ scale: 0.96 }}
      className={baseClasses}
      onMouseMove={handleMouseMove}
      onMouseEnter={() => setIsHovered(true)}
      onMouseLeave={handleMouseLeave}
      onClick={onClick}
    >
      {glowOverlay}
      {content}
    </motion.button>
  );
}
