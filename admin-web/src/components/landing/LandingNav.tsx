'use client';

import { useState, useEffect } from 'react';
import Link from 'next/link';
import { motion, useScroll, useSpring } from 'framer-motion';
import { Scissors, ArrowRight } from 'lucide-react';
import { MagneticButton } from '@/components/landing/MagneticButton';

const LINKS = [
  { href: '#hero', label: 'Home' },
  { href: '#experience', label: 'How it works' },
  { href: '#workflow', label: 'Your visit' },
  { href: '#platform', label: 'For your shop' },
  { href: '#branches', label: 'Locations' },
  { href: '#faq', label: 'FAQ' },
];

export function LandingNav() {
  const [scrolled, setScrolled] = useState(false);
  const { scrollYProgress } = useScroll();
  const scaleX = useSpring(scrollYProgress, { stiffness: 400, damping: 30 });

  useEffect(() => {
    const handleScroll = () => setScrolled(window.scrollY > 48);
    window.addEventListener('scroll', handleScroll, { passive: true });
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

  return (
    <header
      className={`fixed inset-x-0 top-0 z-50 transition-all duration-500 ${
        scrolled
          ? 'border-b border-stone-200/80 bg-white/90 py-3 shadow-sm backdrop-blur-xl'
          : 'bg-transparent py-5'
      }`}
    >
      <div className="mx-auto flex max-w-7xl items-center justify-between px-6 md:px-12 lg:px-16">
        <Link href="/" className="group flex items-center gap-3">
          <motion.div
            whileHover={{ rotate: 12 }}
            transition={{ type: 'spring', stiffness: 400, damping: 18 }}
            className="flex h-10 w-10 items-center justify-center rounded-xl bg-brand text-white shadow-gold-lg"
          >
            <Scissors size={20} />
          </motion.div>
          <div className="flex items-baseline gap-2">
            <span className="font-display text-2xl tracking-wide text-stone-900">KEMEKEM</span>
            <span className="rounded border border-brand/25 bg-brand/10 px-1.5 py-0.5 text-[9px] font-bold uppercase tracking-widest text-brand-dark">
              OS
            </span>
          </div>
        </Link>

        <nav className="hidden items-center gap-7 lg:flex">
          {LINKS.map((link) => (
            <a
              key={link.href}
              href={link.href}
              className="text-sm font-medium text-stone-600 transition-colors hover:text-brand"
            >
              {link.label}
            </a>
          ))}
        </nav>

        <div className="flex items-center gap-3">
          <Link
            href="/book"
            className="hidden rounded-full border border-stone-200 bg-white px-4 py-2 text-xs font-semibold text-stone-600 shadow-sm transition hover:border-brand/40 hover:text-brand sm:block"
          >
            Book haircut
          </Link>
          <MagneticButton href="/login" variant="gold" className="!px-5 !py-2.5 !text-xs">
            Shop login
            <ArrowRight size={14} />
          </MagneticButton>
        </div>
      </div>

      <motion.div
        className="absolute inset-x-0 bottom-0 h-px origin-left bg-gradient-to-r from-brand via-[#d4a017] to-brand"
        style={{ scaleX }}
      />
    </header>
  );
}
