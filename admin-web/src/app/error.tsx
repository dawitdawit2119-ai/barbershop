'use client';

import { useEffect } from 'react';

export default function Error({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  useEffect(() => {
    console.error(error);
  }, [error]);

  return (
    <div className="flex min-h-screen flex-col items-center justify-center bg-[#f7f2ea] px-6 text-center">
      <p className="text-sm font-semibold uppercase tracking-[0.12em] text-brand-dark">Something went wrong</p>
      <h1 className="mt-4 text-3xl font-semibold text-[#120f0d]">We hit a snag</h1>
      <p className="mt-3 max-w-md text-[15px] leading-relaxed text-[#120f0d]/65">
        The page failed to load. Try again, or return home.
      </p>
      <div className="mt-8 flex flex-wrap items-center justify-center gap-4">
        <button
          type="button"
          onClick={reset}
          className="rounded-full bg-[#120f0d] px-6 py-3 text-sm font-semibold text-[#f7f2ea] transition hover:bg-black"
        >
          Try again
        </button>
        <a href="/" className="text-sm font-medium text-[#120f0d]/70 underline-offset-4 hover:text-[#120f0d] hover:underline">
          Go home
        </a>
      </div>
    </div>
  );
}
