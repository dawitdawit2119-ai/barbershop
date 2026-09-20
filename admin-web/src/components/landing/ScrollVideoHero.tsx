'use client';

import { useRef, useEffect, useState } from 'react';
import { motion, useScroll, useTransform, useSpring } from 'framer-motion';
import { usePrefersReducedMotion } from '@/hooks/usePrefersReducedMotion';

const VIDEO_SRC = '/media/barber-transformation.mp4';

const STAGES = [
  { at: 0, label: 'Before', copy: 'Walk in. Unstyled. Ready for a fresh look.' },
  { at: 0.25, label: 'Shape', copy: 'Structure emerges — lines define the cut.' },
  { at: 0.55, label: 'Define', copy: 'Fade precision, beard alignment, the details.' },
  { at: 0.85, label: 'Reveal', copy: 'Sharp, clean, walk out transformed.' },
];

export function ScrollVideoHero() {
  const containerRef = useRef<HTMLDivElement>(null);
  const videoRef = useRef<HTMLVideoElement>(null);
  const reduced = usePrefersReducedMotion();
  const [activeStage, setActiveStage] = useState(0);
  const [ready, setReady] = useState(false);

  const { scrollYProgress } = useScroll({
    target: containerRef,
    offset: ['start start', 'end end'],
  });

  const smooth = useSpring(scrollYProgress, { stiffness: 120, damping: 28 });
  const scale = useTransform(smooth, [0, 0.35, 0.65, 1], [0.88, 1.02, 1, 0.94]);
  const rotateX = useTransform(smooth, [0, 0.4, 1], [10, 0, -3]);
  const clipPath = useTransform(
    smooth,
    [0, 0.2, 0.8, 1],
    [
      'inset(6% 8% 6% 8% round 28px)',
      'inset(0% 0% 0% 0% round 24px)',
      'inset(0% 0% 0% 0% round 24px)',
      'inset(4% 6% 4% 6% round 28px)',
    ],
  );

  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;

    const onMeta = () => setReady(true);
    video.addEventListener('loadedmetadata', onMeta);
    if (video.readyState >= 1) setReady(true);

    if (reduced) {
      video.loop = true;
      video.muted = true;
      void video.play().catch(() => undefined);
      return () => video.removeEventListener('loadedmetadata', onMeta);
    }

    const unsub = smooth.on('change', (p) => {
      if (ready && Number.isFinite(video.duration)) {
        video.currentTime = Math.min(p * video.duration, video.duration - 0.05);
      }
      const stage = STAGES.reduce((acc, s, i) => (p >= s.at ? i : acc), 0);
      setActiveStage(stage);
    });

    return () => {
      unsub();
      video.removeEventListener('loadedmetadata', onMeta);
    };
  }, [smooth, reduced, ready]);

  const stage = STAGES[activeStage];

  return (
    <section
      id="transform"
      ref={containerRef}
      className={`relative bg-white ${reduced ? 'py-20 md:py-28' : 'h-[280vh]'}`}
    >
      <div className={`${reduced ? '' : 'sticky top-0 h-[100svh]'} flex items-center overflow-hidden`}>
        <div className="mx-auto w-full max-w-7xl px-6 md:px-12 lg:px-16">
          <div className="mb-8 max-w-2xl md:mb-10">
            <h2 className="landing-section-title">Watch the transformation</h2>
            <p className="landing-body mt-4">
              Scroll to move through a real cut — from first chair to final reveal. This is the experience Kemekem
              powers behind the scenes.
            </p>
          </div>

          <motion.div
            style={
              reduced
                ? undefined
                : {
                    scale,
                    rotateX,
                    clipPath,
                    transformPerspective: 1200,
                  }
            }
            className="relative overflow-hidden rounded-3xl border border-stone-200 bg-stone-900 shadow-float"
          >
            <video
              ref={videoRef}
              src={VIDEO_SRC}
              muted
              playsInline
              preload="auto"
              className="aspect-[16/10] w-full object-cover md:aspect-[16/9] md:min-h-[420px] md:max-h-[560px]"
              aria-label="Barbershop haircut transformation video"
            />

            <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-stone-900/50 via-transparent to-stone-900/10" />

            <div className="absolute inset-x-0 bottom-0 flex flex-wrap items-end justify-between gap-4 p-6 md:p-8">
              <motion.div
                key={stage.label}
                initial={{ opacity: 0, y: 12 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ duration: 0.35, ease: [0.16, 1, 0.3, 1] }}
                className="rounded-2xl border border-white/15 bg-black/40 px-5 py-3 backdrop-blur-md"
              >
                <p className="font-display text-2xl uppercase tracking-wide text-white md:text-3xl">{stage.label}</p>
                <p className="mt-1 max-w-sm text-sm text-white/75">{stage.copy}</p>
              </motion.div>

              <div className="flex items-center gap-2">
                {STAGES.map((s, i) => (
                  <span
                    key={s.label}
                    className={`h-1.5 rounded-full transition-all duration-300 ${
                      i === activeStage ? 'w-8 bg-brand' : 'w-4 bg-white/30'
                    }`}
                  />
                ))}
              </div>
            </div>

            {!reduced && (
              <p className="absolute right-6 top-6 rounded-full bg-black/40 px-3 py-1 text-[11px] font-medium text-white/70 backdrop-blur-sm">
                Scroll to scrub
              </p>
            )}
          </motion.div>
        </div>
      </div>
    </section>
  );
}
