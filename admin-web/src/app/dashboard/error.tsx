'use client';

import { useEffect } from 'react';

export default function DashboardError({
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
    <div className="flex min-h-[50vh] flex-col items-center justify-center px-6 text-center">
      <h2 className="text-xl font-semibold text-gray-900">Dashboard error</h2>
      <p className="mt-2 max-w-md text-sm text-gray-600">
        This section failed to load. Check that the backend is running, then try again.
      </p>
      <button type="button" onClick={reset} className="btn-primary mt-6">
        Retry
      </button>
    </div>
  );
}
