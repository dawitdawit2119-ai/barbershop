'use client';

export default function GlobalError({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  return (
    <html lang="en">
      <body className="flex min-h-screen flex-col items-center justify-center bg-[#120f0d] px-6 text-center text-[#f7f2ea]">
        <h1 className="text-2xl font-semibold">Application error</h1>
        <p className="mt-3 max-w-md text-sm text-[#f7f2ea]/65">
          {error.message || 'An unexpected error occurred.'}
        </p>
        <button
          type="button"
          onClick={reset}
          className="mt-8 rounded-full bg-brand px-6 py-3 text-sm font-semibold text-[#120f0d]"
        >
          Try again
        </button>
      </body>
    </html>
  );
}
