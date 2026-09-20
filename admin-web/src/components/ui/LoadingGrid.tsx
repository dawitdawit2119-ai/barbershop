export function LoadingGrid({ cards = 3, variant = 'default' }: { cards?: number; variant?: 'default' | 'bento' }) {
  if (variant === 'bento') {
    return (
      <div className="space-y-6 animate-fade-in">
        <div className="shimmer h-32 w-full" />
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {Array.from({ length: cards }).map((_, i) => (
            <div key={i} className="shimmer h-28" />
          ))}
        </div>
        <div className="grid gap-4 md:grid-cols-2">
          <div className="shimmer h-48" />
          <div className="shimmer h-48" />
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-6 animate-fade-in">
      <div className="skeleton h-8 w-48" />
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {Array.from({ length: cards }).map((_, i) => (
          <div key={i} className="card">
            <div className="skeleton mb-3 h-3 w-24" />
            <div className="skeleton h-9 w-32" />
          </div>
        ))}
      </div>
    </div>
  );
}
