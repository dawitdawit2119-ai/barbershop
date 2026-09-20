export function StatusBar({
  online,
  fromCache,
  pendingSync,
  lastSync,
  onSync,
}: {
  online: boolean;
  fromCache: boolean;
  pendingSync: number;
  lastSync: string | null;
  onSync: () => void;
}) {
  return (
    <div className={`status-bar ${online ? 'online' : 'offline'}`}>
      <span style={{ display: 'flex', alignItems: 'center', gap: 6, fontWeight: 600, color: online ? 'var(--success)' : 'var(--danger)' }}>
        <span className={`status-dot ${online ? 'online' : 'offline'}`} />
        {online ? 'Online' : 'Offline mode'}
      </span>

      {fromCache && (
        <span style={{ color: 'var(--warning)', fontSize: 12 }}>Showing cached data</span>
      )}

      {pendingSync > 0 && (
        <>
          <span style={{ color: 'var(--warning)', fontSize: 12, fontWeight: 600 }}>
            {pendingSync} to sync
          </span>
          <button type="button" className="btn-ghost btn-sm" onClick={onSync}>
            Sync now
          </button>
        </>
      )}

      {lastSync && (
        <span style={{ marginLeft: 'auto', color: 'var(--text-dim)', fontSize: 11 }}>
          Updated {new Date(lastSync).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
        </span>
      )}
    </div>
  );
}
