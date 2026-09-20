'use client';

import Link from 'next/link';
import { Scissors } from 'lucide-react';

const FOOTER_LINKS = [
  { href: '#hero', label: 'Home' },
  { href: '#workflow', label: 'Your visit' },
  { href: '#branches', label: 'Locations' },
  { href: '#features', label: 'Features' },
  { href: '#faq', label: 'FAQ' },
  { href: '/book', label: 'Book haircut' },
  { href: '/login', label: 'Shop login' },
];

export function LandingFooter() {
  return (
    <footer className="border-t border-stone-200 bg-white py-16">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <div className="grid gap-10 md:grid-cols-[1.2fr_1fr] md:gap-16">
          <div>
            <div className="flex items-center gap-3">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-brand text-white">
                <Scissors size={18} />
              </div>
              <div>
                <span className="font-display text-xl tracking-wide text-stone-900">KEMEKEM</span>
                <p className="text-xs text-stone-500">Modern barbershops · Addis Ababa</p>
              </div>
            </div>
            <p className="mt-6 max-w-sm text-sm leading-relaxed text-stone-600">
              Book online, skip the guesswork in the waiting room, and keep your style on file — Kemekem makes every
              visit smooth.
            </p>
          </div>

          <nav className="grid grid-cols-2 gap-x-6 gap-y-3 sm:grid-cols-3">
            {FOOTER_LINKS.map((link) =>
              link.href.startsWith('/') ? (
                <Link
                  key={link.href}
                  href={link.href}
                  className="text-sm font-medium text-stone-600 transition hover:text-brand"
                >
                  {link.label}
                </Link>
              ) : (
                <a
                  key={link.href}
                  href={link.href}
                  className="text-sm font-medium text-stone-600 transition hover:text-brand"
                >
                  {link.label}
                </a>
              ),
            )}
          </nav>
        </div>

        <div className="gold-line mt-12" />
        <p className="mt-8 text-center text-xs text-stone-400">
          © {new Date().getFullYear()} Kemekem Grooming. All rights reserved.
        </p>
      </div>
    </footer>
  );
}
