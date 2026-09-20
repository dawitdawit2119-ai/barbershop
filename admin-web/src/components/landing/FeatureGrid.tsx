'use client';

import { useState } from 'react';
import { motion } from 'framer-motion';
import { ArrowRight, Maximize2 } from 'lucide-react';
import { LandingButton } from '@/components/landing/LandingButton';
import { fadeUp, stagger } from '@/components/landing/motion';
import { SeamlessMorphModal, type MorphItem } from '@/components/landing/SeamlessMorphModal';

const MODULE_DATA: (MorphItem & { span: string })[] = [
  {
    id: 'live-floor',
    title: 'Waiting room view',
    subtitle: 'See who is waiting and which chairs are free',
    category: 'For the shop',
    description: 'Front desk and owners see the full picture — open chairs, walk-ins, and appointments at a glance.',
    span: 'lg:col-span-2',
    metrics: [
      { label: 'Wait updates', value: 'Live' },
      { label: 'Chairs tracked', value: 'All' },
      { label: 'Branches', value: '4+' },
    ],
    details: [
      'Walk-in queue with estimated wait time',
      'Chair status updates as soon as a cut starts or finishes',
      'Alerts when the lobby is getting full',
    ],
  },
  {
    id: 'smart-booking',
    title: 'Easy booking',
    subtitle: 'Online slots and walk-ins in one place',
    category: 'For customers',
    description: 'Clients book in under a minute. Cancelled slots go to the next person on the list automatically.',
    span: '',
    metrics: [
      { label: 'Booking time', value: '< 1 min' },
      { label: 'No-shows', value: 'Reduced' },
      { label: 'Rebooking', value: '1 tap' },
    ],
    details: [
      'Pick a barber, time, and service from your phone',
      'Join the digital waitlist when you walk in',
      'Get reminded before your appointment',
    ],
  },
  {
    id: 'payment-verify',
    title: 'Simple checkout',
    subtitle: 'Telebirr, cash, and card at the chair',
    category: 'Payments',
    description: 'Front desk confirms mobile payments quickly. Every sale tied to the right barber and client.',
    span: '',
    metrics: [
      { label: 'Telebirr', value: 'Supported' },
      { label: 'Tips', value: 'Included' },
      { label: 'Receipts', value: 'Instant' },
    ],
    details: [
      'Confirm Telebirr deposits at the desk in seconds',
      'Split between cash and mobile on one bill',
      'Daily totals ready for closing time',
    ],
  },
  {
    id: 'haircut-passport',
    title: 'Style memory',
    subtitle: 'Your cut preferences saved every visit',
    category: 'For customers',
    description: 'Guard sizes, fade notes, and photos from past visits — so your barber always knows what you want.',
    span: 'lg:col-span-2',
    metrics: [
      { label: 'Photo history', value: 'Saved' },
      { label: 'Return visits', value: '+42%' },
      { label: 'Notes', value: 'Permanent' },
    ],
    details: [
      'Fade, guard, and neckline preferences on file',
      'Before-and-after photos from each visit',
      'Rebook your usual barber in one tap',
    ],
  },
  {
    id: 'staff-economics',
    title: 'Barber payouts',
    subtitle: 'Commissions and daily earnings made clear',
    category: 'For barbers',
    description: 'Each barber sees what they earned today. Owners set commission, salary, or chair rental — Kemekem does the math.',
    span: '',
    metrics: [
      { label: 'Daily total', value: 'Live' },
      { label: 'Commission', value: 'Auto' },
      { label: 'Rating', value: '4.9 ★' },
    ],
    details: [
      'Commission, salary, or hybrid pay models',
      'Earnings update when each service completes',
      'Simple barber app — arrived, start, done',
    ],
  },
  {
    id: 'erp-command',
    title: 'Shop dashboard',
    subtitle: 'Revenue, staff, and stock in one place',
    category: 'For owners',
    description: 'Run multiple locations from one screen — finance, inventory, staff schedules, and end-of-day reports.',
    span: 'lg:col-span-3',
    metrics: [
      { label: 'Locations', value: 'Multi' },
      { label: 'Reports', value: 'Daily' },
      { label: 'Inventory', value: 'Tracked' },
    ],
    details: [
      'Revenue and bookings across all branches',
      'Low-stock alerts for blades, products, and supplies',
      'Staff roles and access for each team member',
    ],
  },
];

export function FeatureGrid() {
  const [selectedItem, setSelectedItem] = useState<MorphItem | null>(null);

  return (
    <section id="features" className="bg-surface-muted py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-80px' }}
          variants={stagger}
          className="mb-14 flex flex-col gap-6 md:flex-row md:items-end md:justify-between"
        >
          <div className="max-w-2xl">
            <motion.h2 variants={fadeUp} custom={0} className="landing-section-title">
              Everything your shop needs
            </motion.h2>
            <motion.p variants={fadeUp} custom={1} className="landing-body mt-6">
              Tap any feature to see how it helps customers, barbers, and shop owners day to day.
            </motion.p>
          </div>
          <motion.div variants={fadeUp} custom={2}>
            <LandingButton href="/login" variant="ghost-dark">
              Shop owner login
              <ArrowRight size={14} />
            </LandingButton>
          </motion.div>
        </motion.div>

        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-60px' }}
          variants={stagger}
          className="grid gap-4 md:grid-cols-2 lg:grid-cols-3"
        >
          {MODULE_DATA.map((mod, i) => (
            <motion.div
              key={mod.id}
              role="button"
              tabIndex={0}
              layoutId={`card-container-${mod.id}`}
              onClick={() => setSelectedItem(mod)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' || e.key === ' ') {
                  e.preventDefault();
                  setSelectedItem(mod);
                }
              }}
              variants={fadeUp}
              custom={i}
              whileHover={{ y: -5 }}
              transition={{ type: 'spring', stiffness: 420, damping: 28 }}
              className={`landing-card group cursor-pointer p-8 transition-shadow hover:border-brand/30 hover:shadow-md ${mod.span}`}
            >
              <div className="flex items-center justify-between">
                <span className="rounded-full border border-brand/20 bg-brand/10 px-3 py-1 text-[10px] font-bold uppercase tracking-wider text-brand-dark">
                  {mod.category}
                </span>
                <span className="flex h-8 w-8 items-center justify-center rounded-full bg-stone-100 text-stone-400 transition group-hover:bg-brand group-hover:text-white">
                  <Maximize2 size={14} />
                </span>
              </div>

              <motion.h3
                layoutId={`card-title-${mod.id}`}
                className="mt-6 font-display text-2xl uppercase tracking-wide text-stone-900 md:text-[1.65rem]"
              >
                {mod.title}
              </motion.h3>
              <p className="mt-3 max-w-prose text-sm leading-relaxed text-stone-600">{mod.description}</p>
            </motion.div>
          ))}
        </motion.div>

        <SeamlessMorphModal selectedItem={selectedItem} onClose={() => setSelectedItem(null)} />
      </div>
    </section>
  );
}
