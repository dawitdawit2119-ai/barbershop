'use client';

import { useCallback, useEffect, useRef, useState } from 'react';

type ScrubMode = 'autoplay' | 'scroll' | 'touch' | 'slider';

export function useMediaScrub() {
  const containerRef = useRef<HTMLDivElement>(null);
  const [progress, setProgress] = useState(0);
  const [scrollProgress, setScrollProgress] = useState(0);
  const [mode, setMode] = useState<ScrubMode>('autoplay');
  const modeRef = useRef<ScrubMode>('autoplay');
  const touchStartY = useRef(0);
  const touchStartProgress = useRef(0);

  modeRef.current = mode;

  const setProgressClamped = useCallback((value: number) => {
    setProgress(Math.min(1, Math.max(0, value)));
  }, []);

  useEffect(() => {
    const container = containerRef.current;
    if (!container) return;

    const updateFromScroll = () => {
      const scrollable = container.offsetHeight - window.innerHeight;
      if (scrollable <= 0) return;

      const rect = container.getBoundingClientRect();
      const scrolled = Math.min(Math.max(-rect.top, 0), scrollable);
      const next = scrolled / scrollable;
      setScrollProgress(next);

      if (scrolled > 24 && modeRef.current === 'autoplay') {
        setMode('scroll');
      }

      if (modeRef.current === 'scroll' || (modeRef.current === 'autoplay' && scrolled > 24)) {
        setProgressClamped(next);
      }
    };

    const onScroll = () => updateFromScroll();

    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll, { passive: true });
    updateFromScroll();
    return () => {
      window.removeEventListener('scroll', onScroll);
      window.removeEventListener('resize', onScroll);
    };
  }, [setProgressClamped]);

  useEffect(() => {
    const container = containerRef.current;
    if (!container) return;

    const onTouchStart = (e: TouchEvent) => {
      touchStartY.current = e.touches[0].clientY;
      touchStartProgress.current = progress;
      setMode('touch');
    };

    const onTouchMove = (e: TouchEvent) => {
      const delta = touchStartY.current - e.touches[0].clientY;
      setProgressClamped(touchStartProgress.current + delta * 0.0025);
    };

    container.addEventListener('touchstart', onTouchStart, { passive: true });
    container.addEventListener('touchmove', onTouchMove, { passive: true });
    return () => {
      container.removeEventListener('touchstart', onTouchStart);
      container.removeEventListener('touchmove', onTouchMove);
    };
  }, [progress, setProgressClamped]);

  const setSliderProgress = useCallback(
    (value: number) => {
      setMode('slider');
      setProgressClamped(value);
    },
    [setProgressClamped],
  );

  const exitAutoplay = useCallback(() => setMode('scroll'), []);

  const activeProgress = mode === 'slider' || mode === 'touch' ? progress : scrollProgress;

  return {
    containerRef,
    progress: activeProgress,
    scrollProgress,
    mode,
    setSliderProgress,
    exitAutoplay,
    setProgressClamped,
  };
}
