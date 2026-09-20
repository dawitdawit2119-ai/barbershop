'use client';

import { useCallback, useEffect, useRef, useState } from 'react';

const VIDEO_SRC = '/media/barber-transformation.mp4';

export function useHeroVideo() {
  const videoRef = useRef<HTMLVideoElement>(null);
  const [ready, setReady] = useState(false);
  const [failed, setFailed] = useState(false);
  const [playing, setPlaying] = useState(false);
  const retries = useRef(0);

  const play = useCallback(async () => {
    const video = videoRef.current;
    if (!video) return false;
    video.muted = true;
    try {
      await video.play();
      setPlaying(true);
      return true;
    } catch {
      return false;
    }
  }, []);

  const pause = useCallback(() => {
    videoRef.current?.pause();
    setPlaying(false);
  }, []);

  const seek = useCallback((progress: number) => {
    const video = videoRef.current;
    if (!video || !ready || !Number.isFinite(video.duration)) return;
    video.pause();
    setPlaying(false);
    video.currentTime = Math.min(video.duration - 0.05, Math.max(0, progress * video.duration));
  }, [ready]);

  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;

    const onReady = () => {
      setReady(true);
      setFailed(false);
      void play();
    };

    const onError = () => {
      if (retries.current < 4) {
        retries.current += 1;
        window.setTimeout(() => {
          video.src = VIDEO_SRC;
          video.load();
        }, 400 * retries.current);
        return;
      }
      setFailed(true);
    };

    video.addEventListener('loadeddata', onReady);
    video.addEventListener('canplaythrough', onReady);
    video.addEventListener('error', onError);
    video.src = VIDEO_SRC;
    video.load();

    return () => {
      video.removeEventListener('loadeddata', onReady);
      video.removeEventListener('canplaythrough', onReady);
      video.removeEventListener('error', onError);
    };
  }, [play]);

  return { videoRef, ready, failed, playing, play, pause, seek, VIDEO_SRC };
}
