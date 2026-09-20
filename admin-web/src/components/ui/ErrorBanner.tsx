export function ErrorBanner({ message }: { message: string }) {
  return (
    <div className="card border-red-200 bg-red-50 px-5 py-4 text-sm text-red-700 animate-fade-in">
      {message}
    </div>
  );
}
