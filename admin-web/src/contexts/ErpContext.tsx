'use client';

import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import { api } from '@/lib/api';
import { getSession } from '@/lib/auth';
import type { ErpContext as ErpContextType } from '@/lib/types';

interface ErpContextValue {
  context: ErpContextType | null;
  loading: boolean;
  error: string | null;
  selectedBranchId: string | null;
  setSelectedBranchId: (id: string) => void;
  refresh: () => Promise<void>;
  can: (permission: string) => boolean;
}

const ErpContext = createContext<ErpContextValue | null>(null);

const BRANCH_KEY = 'erp_selected_branch';

export function ErpProvider({ children }: { children: React.ReactNode }) {
  const [context, setContext] = useState<ErpContextType | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [selectedBranchId, setSelectedBranchIdState] = useState<string | null>(null);

  const load = useCallback(async () => {
    if (!getSession()) return;
    setLoading(true);
    setError(null);
    try {
      const ctx = await api.erpContext();
      setContext(ctx);

      const stored = typeof window !== 'undefined' ? localStorage.getItem(BRANCH_KEY) : null;
      const sessionBranch = ctx.currentUser.branchId;
      const activeBranches = ctx.branches.filter((b) => b.active);
      const activeIds = new Set(activeBranches.map((b) => b.id));
      const preferred =
        stored && activeIds.has(stored)
          ? stored
          : sessionBranch && activeIds.has(sessionBranch)
            ? sessionBranch
            : activeBranches[0]?.id ?? ctx.branches[0]?.id ?? null;
      setSelectedBranchIdState(preferred);
      if (preferred) localStorage.setItem(BRANCH_KEY, preferred);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load ERP context');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const setSelectedBranchId = useCallback((id: string) => {
    const match = context?.branches.find((b) => b.id === id);
    if (match && !match.active) return;
    setSelectedBranchIdState(id);
    localStorage.setItem(BRANCH_KEY, id);
  }, [context?.branches]);

  const can = useCallback(
    (permission: string) => {
      if (!context) return false;
      return context.permissions.includes(permission);
    },
    [context],
  );

  const value = useMemo(
    () => ({
      context,
      loading,
      error,
      selectedBranchId,
      setSelectedBranchId,
      refresh: load,
      can,
    }),
    [context, loading, error, selectedBranchId, setSelectedBranchId, load, can],
  );

  return <ErpContext.Provider value={value}>{children}</ErpContext.Provider>;
}

export function useErp() {
  const ctx = useContext(ErpContext);
  if (!ctx) throw new Error('useErp must be used within ErpProvider');
  return ctx;
}
