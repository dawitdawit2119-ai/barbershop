'use client';

import { motion } from 'framer-motion';
import { Clock, MapPin, Users } from 'lucide-react';
import { fadeUp, stagger } from '@/components/landing/motion';

const BRANCHES = [
  {
    name: 'Kemekem Bole',
    area: 'Bole Road',
    hours: '8:00 – 21:00',
    chairs: { open: 3, total: 6 },
    queue: 2,
    barbers: ['Dawit', 'Yonas', 'Abel'],
    status: 'busy' as const,
  },
  {
    name: 'Kemekem Kazanchis',
    area: 'Kazanchis',
    hours: '9:00 – 20:00',
    chairs: { open: 5, total: 5 },
    queue: 0,
    barbers: ['Mekonnen', 'Solomon'],
    status: 'open' as const,
  },
  {
    name: 'Kemekem Sarbet',
    area: 'Sarbet',
    hours: '8:30 – 21:30',
    chairs: { open: 2, total: 4 },
    queue: 4,
    barbers: ['Henok', 'Biniam'],
    status: 'busy' as const,
  },
  {
    name: 'Kemekem Piassa',
    area: 'Piassa',
    hours: '7:30 – 19:00',
    chairs: { open: 4, total: 4 },
    queue: 1,
    barbers: ['Tesfaye', 'Getachew', 'Samuel'],
    status: 'open' as const,
  },
];

const STATUS_STYLE = {
  open: { dot: 'bg-emerald-500', label: 'Walk-ins welcome', text: 'text-emerald-700' },
  busy: { dot: 'bg-amber-500', label: 'Short wait', text: 'text-amber-700' },
};

export function BranchNetwork() {
  return (
    <section id="branches" className="bg-page py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-60px' }}
          variants={stagger}
          className="max-w-2xl"
        >
          <motion.h2 variants={fadeUp} custom={0} className="landing-section-title">
            Find a chair near you
          </motion.h2>
          <motion.p variants={fadeUp} custom={1} className="landing-body mt-6">
            Four Kemekem locations across Addis Ababa. See open chairs and wait times before you head out.
          </motion.p>
        </motion.div>

        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true, margin: '-40px' }}
          variants={stagger}
          className="mt-14 grid gap-4 md:grid-cols-2"
        >
          {BRANCHES.map((branch, i) => {
            const style = STATUS_STYLE[branch.status];
            return (
              <motion.article
                key={branch.name}
                variants={fadeUp}
                custom={i}
                whileHover={{ y: -4 }}
                className="landing-card group relative overflow-hidden p-6 md:p-7"
              >
                <div className="flex items-start justify-between gap-4">
                  <div>
                    <h3 className="font-display text-2xl uppercase tracking-wide text-stone-900">{branch.name}</h3>
                    <p className="mt-1 flex items-center gap-1.5 text-sm text-stone-500">
                      <MapPin size={13} />
                      {branch.area}
                    </p>
                  </div>
                  <span className={`flex items-center gap-1.5 text-xs font-medium ${style.text}`}>
                    <span className={`h-1.5 w-1.5 rounded-full ${style.dot}`} />
                    {style.label}
                  </span>
                </div>

                <div className="mt-6 grid grid-cols-3 gap-3 border-t border-stone-100 pt-6">
                  <div>
                    <p className="flex items-center gap-1 text-[10px] font-semibold uppercase tracking-wider text-stone-400">
                      <Clock size={11} /> Hours
                    </p>
                    <p className="mt-1 text-sm font-medium text-stone-800">{branch.hours}</p>
                  </div>
                  <div>
                    <p className="text-[10px] font-semibold uppercase tracking-wider text-stone-400">Chairs open</p>
                    <p className="mt-1 text-sm font-medium text-stone-800">
                      {branch.chairs.open} of {branch.chairs.total}
                    </p>
                  </div>
                  <div>
                    <p className="flex items-center gap-1 text-[10px] font-semibold uppercase tracking-wider text-stone-400">
                      <Users size={11} /> Waiting
                    </p>
                    <p className="mt-1 text-sm font-medium text-stone-800">{branch.queue} ahead</p>
                  </div>
                </div>

                <p className="mt-4 text-xs text-stone-500">Barbers today: {branch.barbers.join(' · ')}</p>
              </motion.article>
            );
          })}
        </motion.div>
      </div>
    </section>
  );
}
