'use client';

import { useRef, useEffect, useState } from 'react';
import {
  motion,
  useScroll,
  useTransform,
  useSpring,
  useMotionValue,
  useMotionTemplate,
} from 'framer-motion';
import { ArrowRight, MapPin, Play } from 'lucide-react';
import { MagneticButton } from '@/components/landing/MagneticButton';
import { usePrefersReducedMotion } from '@/hooks/usePrefersReducedMotion';

const VIDEO_SRC = '/media/barber-transformation.mp4';

const STAGES = [
  { at: 0, word: 'Before', line: 'Every great cut starts here.' },
  { at: 0.28, word: 'Shape', line: 'Lines and structure take form.' },
  { at: 0.58, word: 'Define', line: 'Fade, beard, precision detail.' },
  { at: 0.82, word: 'Reveal', line: 'Walk out looking your best.' },
];

const HEADLINE_LINES = ['BOOK YOUR', 'CHAIR.', 'WALK OUT', 'SHARP.'];

export function CinematicHero() {
  const containerRef = useRef<HTMLDivElement>(null);
  const videoRef = useRef<HTMLVideoElement>(null);
  const reduced = usePrefersReducedMotion();
  const [videoReady, setVideoReady] = useState(false);
  const [activeStage, setActiveStage] = useState(0);
  const [isPlaying, setIsPlaying] = useState(false);

  const mouseX = useMotionValue(0);
  const mouseY = useMotionValue(0);
  const tiltX = useTransform(mouseY, [-0.5, 0.5], [6, -6]);
  const tiltY = useTransform(mouseX, [-0.5, 0.5], [-8, 8]);
  const spotX = useTransform(mouseX, (v) => `${50 + v * 30}%`);
  const spotY = useTransform(mouseY, (v) => `${40 + v * 20}%`);
  const spotlight = useMotionTemplate`radial-gradient(680px circle at ${spotX} ${spotY}, rgba(212,160,23,0.09), transparent 65%)`;

  const { scrollYProgress } = useScroll({
    target: containerRef,
    offset: ['start start', 'end end'],
  });

  const smoothProgress = useSpring(scrollYProgress, { stiffness: 90, damping: 26 });

  const copyY = useTransform(smoothProgress, [0, 0.45, 1], [0, -30, -80]);
  const copyOpacity = useTransform(smoothProgress, [0, 0.55, 0.85], [1, 1, 0]);
  const videoScale = useTransform(smoothProgress, [0, 0.5, 1], [1, 1.04, 1.08]);
  const videoY = useTransform(smoothProgress, [0, 1], [0, -40]);
  const frameClip = useTransform(
    smoothProgress,
    [0, 0.25, 0.75, 1],
    [
      'inset(0% 0% 0% 0% round 32px)',
      'inset(0% 0% 0% 0% round 28px)',
      'inset(0% 0% 0% 0% round 24px)',
      'inset(2% 2% 2% 2% round 32px)',
    ],
  );

  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;

    const onMeta = () => setVideoReady(true);
    video.addEventListener('loadedmetadata', onMeta);
    if (video.readyState >= 1) setVideoReady(true);

    if (reduced) {
      video.loop = true;
      video.muted = true;
      void video.play().then(() => setIsPlaying(true)).catch(() => undefined);
      return () => video.removeEventListener('loadedmetadata', onMeta);
    }

    const unsub = smoothProgress.on('change', (p) => {
      if (videoReady && Number.isFinite(video.duration)) {
        video.currentTime = Math.min(Math.max(p * video.duration, 0), video.duration - 0.04);
      }
      const stage = STAGES.reduce((acc, s, i) => (p >= s.at ? i : acc), 0);
      setActiveStage(stage);
    });

    return () => {
      unsub();
      video.removeEventListener('loadedmetadata', onMeta);
    };
  }, [smoothProgress, reduced, videoReady]);

  const handlePlayPreview = () => {
    const video = videoRef.current;
    if (!video) return;
    video.muted = true;
    video.loop = true;
    void video.play().then(() => setIsPlaying(true)).catch(() => undefined);
  };

  const stage = STAGES[activeStage];

  return (
    <section
      id="hero"
      ref={containerRef}
      className={`relative bg-page ${reduced ? 'min-h-[100svh]' : 'h-[220vh]'}`}
    >
      <div className={`${reduced ? '' : 'sticky top-0'} flex min-h-[100svh] flex-col overflow-hidden`}>
        {/* Ambient background */}
        <motion.div className="pointer-events-none absolute inset-0" style={{ background: spotlight }} />
        <div
          className="pointer-events-none absolute inset-0 opacity-[0.35]"
          style={{
            backgroundImage: `url("data:image/svg+xml,%3Csvg viewBox='0 0 256 256' xmlns='http://www.w3.org/2000/svg'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='0.85' numOctaves='4' stitchTiles='stitch'/%3E%3C/filter%3E%3Crect width='100%25' height='100%25' filter='url(%23n)' opacity='0.04'/%3E%3C/svg%3E")`,
          }}
        />
        <div className="pointer-events-none absolute -right-32 top-20 h-[520px] w-[520px] rounded-full bg-brand/[0.07] blur-3xl" />
        <div className="pointer-events-none absolute -left-24 bottom-0 h-80 w-80 rounded-full bg-amber-100/80 blur-3xl" />

        <div
          className="relative mx-auto flex w-full max-w-[90rem] flex-1 flex-col px-6 pb-12 pt-28 md:px-10 md:pb-16 md:pt-32 lg:grid lg:grid-cols-[0.44fr_0.56fr] lg:items-center lg:gap-10 lg:px-14 lg:pb-20 xl:gap-14"
          onPointerMove={(e) => {
            const rect = e.currentTarget.getBoundingClientRect();
            mouseX.set((e.clientX - rect.left) / rect.width - 0.5);
            mouseY.set((e.clientY - rect.top) / rect.height - 0.5);
          }}
        >
          {/* Copy column */}
          <motion.div style={{ y: reduced ? 0 : copyY, opacity: reduced ? 1 : copyOpacity }} className="relative z-10">
            <motion.p
              initial={{ opacity: 0, x: -16 }}
              animate={{ opacity: 1, x: 0 }}
              transition={{ duration: 0.6, ease: [0.16, 1, 0.3, 1] }}
              className="mb-6 flex items-center gap-2 text-sm font-medium text-stone-600"
            >
              <MapPin size={15} className="text-brand" />
              Addis Ababa · Kemekem barbershops
            </motion.p>

            <h1 className="landing-display text-[clamp(3.5rem,9vw,7.5rem)] uppercase leading-[0.88] text-stone-900">
              {HEADLINE_LINES.map((line, i) => (
                <motion.span
                  key={line}
                  initial={reduced ? false : { opacity: 0, y: 48, rotateX: -40 }}
                  animate={{ opacity: 1, y: 0, rotateX: 0 }}
                  transition={{
                    duration: 0.75,
                    delay: 0.08 + i * 0.09,
                    ease: [0.16, 1, 0.3, 1],
                  }}
                  className={`block ${line === 'CHAIR.' || line === 'SHARP.' ? 'text-brand' : ''}`}
                  style={{ transformPerspective: 800 }}
                >
                  {line}
                </motion.span>
              ))}
            </h1>

            <motion.p
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.55, duration: 0.6, ease: [0.16, 1, 0.3, 1] }}
              className="mt-8 max-w-md text-lg leading-relaxed text-stone-600 md:text-xl"
            >
              Book online, join the queue from your phone, and pay your way — at barbershops that remember exactly how
              you like your cut.
            </motion.p>

            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.68, duration: 0.6, ease: [0.16, 1, 0.3, 1] }}
              className="mt-10 flex flex-wrap items-center gap-4"
            >
              <MagneticButton href="/book" variant="gold" className="!px-8 !py-4 !text-base">
                Book a haircut
                <ArrowRight size={18} />
              </MagneticButton>
              <MagneticButton href="/login" variant="ghost" className="!px-8 !py-4 !text-base">
                Shop owner login
              </MagneticButton>
            </motion.div>

            {!reduced && (
              <motion.p
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                transition={{ delay: 1.1 }}
                className="mt-10 text-sm text-stone-500"
              >
                Scroll to watch a cut unfold ↓
              </motion.p>
            )}
          </motion.div>

          {/* Video column */}
          <motion.div
            style={
              reduced
                ? undefined
                : {
                    scale: videoScale,
                    y: videoY,
                    rotateX: tiltX,
                    rotateY: tiltY,
                    transformPerspective: 1400,
                  }
            }
            className="relative z-10 mt-12 lg:mt-0"
          >
            <div className="absolute -inset-3 rounded-[2rem] bg-gradient-to-br from-brand/20 via-transparent to-amber-200/30 blur-sm" />

            <motion.div
              style={reduced ? undefined : { clipPath: frameClip }}
              className="relative overflow-hidden rounded-[2rem] border border-stone-200/80 bg-stone-900 shadow-[0_32px_64px_-12px_rgba(28,25,23,0.22)]"
            >
              <video
                ref={videoRef}
                src={VIDEO_SRC}
                muted
                playsInline
                preload="auto"
                poster=""
                className="aspect-[4/5] w-full object-cover sm:aspect-[3/4] lg:aspect-[4/5] lg:min-h-[520px] lg:max-h-[min(78vh,680px)]"
                aria-label="Barbershop haircut transformation"
              />

              <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-stone-950/70 via-stone-950/5 to-stone-950/20" />

              {/* Stage overlay */}
              <div className="absolute inset-x-0 bottom-0 p-6 md:p-8">
                <motion.div
                  key={stage.word}
                  initial={{ opacity: 0, y: 16 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ duration: 0.35, ease: [0.16, 1, 0.3, 1] }}
                >
                  <p className="font-display text-4xl uppercase tracking-wide text-white md:text-5xl">{stage.word}</p>
                  <p className="mt-1 text-sm text-white/75 md:text-base">{stage.line}</p>
                </motion.div>

                <div className="mt-5 flex items-center gap-2">
                  {STAGES.map((s, i) => (
                    <div
                      key={s.word}
                      className={`h-1 rounded-full transition-all duration-500 ${
                        i === activeStage ? 'w-10 bg-brand' : 'w-5 bg-white/25'
                      }`}
                    />
                  ))}
                </div>
              </div>

              {/* Play fallback before scroll */}
              {!isPlaying && !reduced && (
                <button
                  type="button"
                  onClick={handlePlayPreview}
                  className="absolute inset-0 flex items-center justify-center bg-stone-900/20 transition hover:bg-stone-900/30"
                  aria-label="Play transformation preview"
                >
                  <span className="flex h-16 w-16 items-center justify-center rounded-full bg-white/95 text-brand shadow-lg transition hover:scale-105">
                    <Play size={28} className="ml-1" fill="currentColor" />
                  </span>
                </button>
              )}

              <div className="absolute left-5 top-5 rounded-full border border-white/20 bg-black/30 px-3 py-1.5 text-[11px] font-semibold uppercase tracking-wider text-white/90 backdrop-blur-sm">
                Live transformation
              </div>
            </motion.div>

            {/* Floating chips */}
            <motion.div
              initial={{ opacity: 0, x: 20 }}
              animate={{ opacity: 1, x: 0 }}
              transition={{ delay: 0.9, duration: 0.5 }}
              className="absolute -right-2 top-8 hidden rounded-2xl border border-stone-200 bg-white px-4 py-3 shadow-card md:block lg:-right-6"
            >
              <p className="text-[10px] font-semibold uppercase tracking-wider text-stone-400">Now open</p>
              <p className="font-display text-xl text-stone-900">Bole · 3 chairs</p>
            </motion.div>

            <motion.div
              initial={{ opacity: 0, x: -20 }}
              animate={{ opacity: 1, x: 0 }}
              transition={{ delay: 1.05, duration: 0.5 }}
              className="absolute -left-2 bottom-24 hidden rounded-2xl border border-stone-200 bg-white px-4 py-3 shadow-card md:block lg:-left-6"
            >
              <p className="text-[10px] font-semibold uppercase tracking-wider text-stone-400">Rated</p>
              <p className="font-display text-xl text-brand">4.95 ★</p>
            </motion.div>
          </motion.div>
        </div>

        {/* Scroll cue */}
        <motion.div
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          transition={{ delay: 1.3 }}
          className="relative z-10 flex justify-center pb-8"
        >
          <motion.div
            animate={{ y: [0, 6, 0] }}
            transition={{ duration: 2, repeat: Infinity, ease: 'easeInOut' }}
            className="flex flex-col items-center gap-2"
          >
            <span className="h-10 w-px bg-gradient-to-b from-brand/60 to-transparent" />
          </motion.div>
        </motion.div>
      </div>
    </section>
  );
}
