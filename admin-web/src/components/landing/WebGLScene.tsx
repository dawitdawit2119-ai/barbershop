'use client';

import dynamic from 'next/dynamic';

export const WebGLScene = dynamic(
  () => import('@/components/landing/WebGLSceneInner').then((m) => m.WebGLSceneInner),
  {
    ssr: false,
    loading: () => (
      <div
        className="absolute inset-0 bg-page"
        style={{
          background:
            'radial-gradient(ellipse 80% 60% at 65% 40%, rgba(212,160,23,0.06) 0%, transparent 60%), #faf9f7',
        }}
      />
    ),
  },
);
