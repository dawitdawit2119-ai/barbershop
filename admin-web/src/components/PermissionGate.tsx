'use client';

import { useErp } from '@/contexts/ErpContext';

export function PermissionGate({
  permission,
  children,
  fallback,
}: {
  permission: string | string[];
  children: React.ReactNode;
  fallback?: React.ReactNode;
}) {
  const { can, loading } = useErp();
  if (loading) return null;
  const allowed = Array.isArray(permission)
    ? permission.some((code) => can(code))
    : can(permission);
  if (!allowed) return <>{fallback ?? null}</>;
  return <>{children}</>;
}
