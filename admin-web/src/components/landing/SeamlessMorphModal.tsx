'use client';

import { motion, AnimatePresence } from 'framer-motion';
import { X, Check, ArrowUpRight } from 'lucide-react';
import Link from 'next/link';

export type MorphItem = {
  id: string;
  title: string;
  subtitle: string;
  description: string;
  category: string;
  details: string[];
  metrics: { label: string; value: string }[];
};

export function SeamlessMorphModal({
  selectedItem,
  onClose,
}: {
  selectedItem: MorphItem | null;
  onClose: () => void;
}) {
  return (
    <AnimatePresence>
      {selectedItem && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 md:p-8">
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            onClick={onClose}
            className="absolute inset-0 bg-stone-900/40 backdrop-blur-sm"
          />

          <motion.div
            layoutId={`card-container-${selectedItem.id}`}
            className="relative z-10 max-h-[90vh] w-full max-w-4xl overflow-y-auto rounded-3xl border border-stone-200 bg-white p-6 shadow-float md:p-10"
            transition={{ type: 'spring', stiffness: 300, damping: 32 }}
          >
            <button
              type="button"
              onClick={onClose}
              className="absolute right-5 top-5 z-20 flex h-10 w-10 items-center justify-center rounded-full bg-stone-100 text-stone-600 transition hover:bg-stone-200"
            >
              <X size={20} />
            </button>

            <span className="rounded-full border border-brand/20 bg-brand/10 px-3 py-1 text-[10px] font-bold uppercase tracking-wider text-brand-dark">
              {selectedItem.category}
            </span>

            <motion.h2
              layoutId={`card-title-${selectedItem.id}`}
              className="mt-4 font-display text-4xl uppercase tracking-wide text-stone-900 md:text-5xl"
            >
              {selectedItem.title}
            </motion.h2>

            <p className="mt-2 text-lg text-stone-600">{selectedItem.subtitle}</p>

            <div className="mt-6 rounded-2xl border border-stone-100 bg-stone-50 p-6">
              <p className="text-base leading-relaxed text-stone-600">{selectedItem.description}</p>
            </div>

            <div className="mt-8 grid grid-cols-2 gap-3 md:grid-cols-3">
              {selectedItem.metrics.map((m) => (
                <div key={m.label} className="rounded-xl border border-stone-100 bg-stone-50 p-4 text-center">
                  <p className="font-display text-2xl text-brand">{m.value}</p>
                  <p className="mt-1 text-xs text-stone-500">{m.label}</p>
                </div>
              ))}
            </div>

            <div className="mt-8">
              <h3 className="text-xs font-bold uppercase tracking-wider text-stone-400">What you get</h3>
              <ul className="mt-4 space-y-3">
                {selectedItem.details.map((detail) => (
                  <li key={detail} className="flex items-start gap-3 text-sm text-stone-600">
                    <Check size={16} className="mt-0.5 shrink-0 text-brand" />
                    <span>{detail}</span>
                  </li>
                ))}
              </ul>
            </div>

            <div className="mt-10 flex flex-wrap items-center gap-4">
              <Link href="/login" className="landing-btn landing-btn-gold">
                Learn more
                <ArrowUpRight size={16} />
              </Link>
              <button type="button" onClick={onClose} className="landing-btn landing-btn-ghost-dark">
                Close
              </button>
            </div>
          </motion.div>
        </div>
      )}
    </AnimatePresence>
  );
}
