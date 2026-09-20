import Link from 'next/link';

export default function NotFound() {
  return (
    <div className="flex min-h-screen flex-col items-center justify-center bg-[#f7f2ea] px-6 text-center">
      <p className="text-sm font-semibold uppercase tracking-[0.12em] text-brand-dark">404</p>
      <h1 className="mt-4 text-3xl font-semibold text-[#120f0d]">Page not found</h1>
      <p className="mt-3 max-w-md text-[15px] leading-relaxed text-[#120f0d]/65">
        This route does not exist. Head back to the landing page or sign in to the dashboard.
      </p>
      <div className="mt-8 flex flex-wrap items-center justify-center gap-4">
        <Link
          href="/"
          className="rounded-full bg-[#120f0d] px-6 py-3 text-sm font-semibold text-[#f7f2ea] transition hover:bg-black"
        >
          Home
        </Link>
        <Link href="/login" className="text-sm font-medium text-[#120f0d]/70 underline-offset-4 hover:underline">
          Sign in
        </Link>
      </div>
    </div>
  );
}
