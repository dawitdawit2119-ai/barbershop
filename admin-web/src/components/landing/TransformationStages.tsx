'use client';

import { useEffect, useRef, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { fadeUp, stagger } from '@/components/landing/motion';

const STAGES = [
  { label: 'Before', pct: 0, copy: 'Walk in. Unstyled. Ready for change.' },
  { label: 'Shape', pct: 0.25, copy: 'Structure emerges. Lines define the look.' },
  { label: 'Define', pct: 0.55, copy: 'Fade precision. Beard alignment. Detail work.' },
  { label: 'Reveal', pct: 0.85, copy: 'Fresh. Sharp. Walk out transformed.' },
];

export function TransformationStages() {
  const videoRef = useRef<HTMLVideoElement>(null);
  const [active, setActive] = useState(0);

  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;
    video.muted = true;
    video.playsInline = true;
    video.src = '/media/barber-transformation.mp4';
    video.load();
  }, []);

  function seekToStage(index: number) {
    const video = videoRef.current;
    if (!video?.duration) return;
    setActive(index);
    video.currentTime = STAGES[index].pct * video.duration;
    void video.play().then(() => setTimeout(() => video.pause(), 800));
  }

  return (
    <section id="transform" className="bg-[#120f0d] py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-6 md:px-12 lg:px-16">
        <motion.div
          initial="hidden"
          whileInView="visible"
          viewport={{ once: true }}
          variants={stagger}
          className="mb-16 max-w-2xl"
        >
          <motion.h2 variants={fadeUp} custom={0} className="landing-section-title text-[#f7f2ea]">
            Four stages. One chair.
          </motion.h2>
          <motion.p variants={fadeUp} custom={1} className="landing-body mt-5">
            Tap a stage to jump through the cut — the same journey customers scroll through above.
          </motion.p>
        </motion.div>

        <div className="grid items-stretch gap-0 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.15fr)]">
          <div className="flex flex-col border border-white/10 lg:border-r-0">
            {STAGES.map((stage, i) => (
              <button
                key={stage.label}
                type="button"
                onClick={() => seekToStage(i)}
                className={`flex flex-1 flex-col justify-center border-b border-white/10 px-6 py-8 text-left transition last:border-b-0 md:px-8 ${
                  active === i ? 'bg-brand/10' : 'hover:bg-white/[0.03]'
                }`}
              >
                <span
                  className={`landing-display text-[13px] tracking-[0.16em] ${
                    active === i ? 'text-brand' : 'text-white/30'
                  }`}
                >
                  {String(i + 1).padStart(2, '0')}
                </span>
                <p className={`mt-2 text-[20px] font-semibold ${active === i ? 'text-[#f7f2ea]' : 'text-white/45'}`}>
                  {stage.label}
                </p>
                <p className="mt-2 text-[14px] leading-relaxed text-white/40">{stage.copy}</p>
              </button>
            ))}
          </div>

          <div className="relative min-h-[280px] overflow-hidden border border-white/10 lg:border-l-0">
            <video
              ref={videoRef}
              className="absolute inset-0 h-full w-full object-cover"
              playsInline
              muted
              preload="metadata"
            />
            <div className="absolute inset-0 bg-gradient-to-t from-[#120f0d] via-transparent to-transparent" />
            <div className="absolute inset-x-0 bottom-0 flex items-center justify-between px-6 py-5">
              <AnimatePresence mode="wait">
                <motion.p
                  key={STAGES[active].label}
                  initial={{ opacity: 0, y: 8 }}
                  animate={{ opacity: 1, y: 0 }}
                  exit={{ opacity: 0, y: -8 }}
                  className="landing-display text-[24px] text-[#f7f2ea]"
                >
                  {STAGES[active].label}
                </motion.p>
              </AnimatePresence>
              <p className="text-[12px] font-medium tabular-nums text-white/35">
                {active + 1}/{STAGES.length}
              </p>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
