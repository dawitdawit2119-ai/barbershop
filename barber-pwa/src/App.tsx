import { useEffect, useState } from 'react';
import { LoginScreen } from './components/LoginScreen';
import { BarberWorkspace } from './components/BarberWorkspace';
import { getSession } from './lib/auth';

export default function App() {
  const [session, setSession] = useState(getSession());
  const [booting, setBooting] = useState(true);

  useEffect(() => {
    setBooting(false);
    const onStorage = () => setSession(getSession());
    window.addEventListener('storage', onStorage);
    return () => window.removeEventListener('storage', onStorage);
  }, []);

  if (booting) {
    return (
      <div className="login-shell">
        <div style={{ color: 'var(--brand)', fontWeight: 600 }}>Loading…</div>
      </div>
    );
  }

  if (!session) {
    return <LoginScreen onLogin={() => setSession(getSession())} />;
  }

  return <BarberWorkspace session={session} onLogout={() => setSession(null)} />;
}
