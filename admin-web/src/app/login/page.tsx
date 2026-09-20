'use client';

import { FormEvent, useState } from 'react';
import { useRouter } from 'next/navigation';
import { ArrowRight, Scissors, Sparkles } from 'lucide-react';
import { login } from '@/lib/api';
import { AmbientBackground } from '@/components/AmbientBackground';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { PasswordInput } from '@/components/ui/PasswordInput';

export default function LoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError('');
    try {
      const session = await login(email, password);
      router.push(session.role === 'SUPER_ADMIN' ? '/platform/tenants' : '/dashboard');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Invalid email or password. Try admin@kemekem.et');
    } finally {
      setLoading(false);
    }
  }

  function fillDemo() {
    setEmail('admin@kemekem.et');
    setPassword('password123');
  }

  function fillSuperAdmin() {
    setEmail('superadmin@barbershop.et');
    setPassword('password123');
  }

  return (
    <div className="relative flex min-h-screen flex-col bg-surface-canvas lg:flex-row">
      <AmbientBackground />

      <div className="relative flex flex-1 flex-col justify-between overflow-hidden border-b border-gray-200 bg-gradient-to-br from-amber-50 via-white to-gray-50 p-8 lg:border-b-0 lg:border-r lg:p-12">
        <div className="relative flex items-center gap-3">
          <div className="flex h-12 w-12 items-center justify-center rounded-2xl bg-brand text-gray-900 shadow-glow">
            <Scissors size={24} />
          </div>
          <div>
            <p className="font-display text-lg font-black tracking-wide text-gray-900">Barbershop OS</p>
            <p className="text-xs text-gray-500">ERP command center</p>
          </div>
        </div>

        <div className="relative my-10 max-w-lg animate-slide-up lg:my-0">
          <div className="mb-4 inline-flex items-center gap-2 rounded-full bg-amber-50 px-3 py-1 text-xs font-semibold text-brand-dark ring-1 ring-amber-200">
            <Sparkles size={14} />
            Light workspace · full control
          </div>
          <h2 className="font-display text-4xl font-extrabold leading-[1.05] tracking-tight text-gray-900 lg:text-5xl">
            Run every branch from one place
          </h2>
          <p className="mt-5 text-lg leading-relaxed text-gray-600">
            Live queues, payments, inventory, staff — one consistent dashboard for your whole operation.
          </p>
          <ul className="mt-8 grid gap-3 sm:grid-cols-3 lg:grid-cols-1">
            {['Real-time shop floor', 'Payment verification', 'Multi-branch analytics'].map((item) => (
              <li key={item} className="flex items-center gap-2 text-sm text-gray-500">
                <span className="h-1.5 w-1.5 rounded-full bg-brand" />
                {item}
              </li>
            ))}
          </ul>
        </div>

        <p className="relative text-xs text-gray-400">Ethiopia · Barbershop ERP</p>
      </div>

      <div className="flex flex-1 items-center justify-center p-6 lg:p-10">
        <div className="w-full max-w-md animate-slide-up">
          <div className="card p-8 shadow-float">
            <h1 className="font-display text-2xl font-extrabold text-gray-900">Sign in</h1>
            <p className="mt-1 text-sm text-gray-500">Enter your admin credentials</p>

            {error && (
              <p className="mt-5 rounded-2xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700 animate-fade-in">
                {error}
              </p>
            )}

            <form onSubmit={onSubmit} className="mt-6 space-y-4">
              <FormField label="Email">
                <Input
                  type="email"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="admin@kemekem.et"
                  autoComplete="email"
                  required
                />
              </FormField>

              <FormField label="Password">
                <PasswordInput
                  value={password}
                  onChange={setPassword}
                  autoComplete="current-password"
                  required
                />
              </FormField>

              <button type="submit" disabled={loading} className="btn-brand mt-2 w-full py-3.5">
                {loading ? (
                  'Signing in…'
                ) : (
                  <>
                    Continue to dashboard
                    <ArrowRight size={18} />
                  </>
                )}
              </button>
            </form>

            <div className="mt-5 grid gap-3 sm:grid-cols-2">
              <button
                type="button"
                onClick={fillDemo}
                className="rounded-2xl border border-gray-200 bg-gray-50 px-4 py-3 text-left transition-colors hover:bg-gray-100"
              >
                <p className="text-xs font-semibold uppercase tracking-wider text-gray-400">Shop admin</p>
                <p className="mt-1 text-sm font-medium text-gray-900">admin@kemekem.et</p>
                <p className="text-xs text-gray-500">password123</p>
              </button>
              <button
                type="button"
                onClick={fillSuperAdmin}
                className="rounded-2xl border border-gray-200 bg-gray-900 px-4 py-3 text-left text-white transition-colors hover:bg-gray-800"
              >
                <p className="text-xs font-semibold uppercase tracking-wider text-gray-400">Platform super admin</p>
                <p className="mt-1 text-sm font-medium">superadmin@barbershop.et</p>
                <p className="text-xs text-gray-400">password123</p>
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
