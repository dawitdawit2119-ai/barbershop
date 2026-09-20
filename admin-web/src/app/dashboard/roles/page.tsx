'use client';

import { Plus, Shield } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { Modal } from '@/components/ui/Modal';
import { Checkbox } from '@/components/ui/Checkbox';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { Textarea } from '@/components/ui/Textarea';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import type { ErpRole } from '@/lib/types';

export default function RolesPage() {
  const { context, refresh, can } = useErp();
  const isOwner = context?.currentUser.role === 'OWNER';
  const [roles, setRoles] = useState<ErpRole[]>([]);
  const [loading, setLoading] = useState(true);
  const [modalOpen, setModalOpen] = useState(false);
  const [editing, setEditing] = useState<ErpRole | null>(null);
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      setRoles(await api.erpRoles());
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  function openCreate() {
    setEditing(null);
    setName('');
    setDescription('');
    setSelected(new Set());
    setModalOpen(true);
  }

  function openEdit(role: ErpRole) {
    if (role.system && !isOwner) {
      setError('Only owners can edit system roles');
      return;
    }
    setError(null);
    setEditing(role);
    setName(role.name);
    setDescription(role.description ?? '');
    setSelected(new Set(role.permissions));
    setModalOpen(true);
  }

  function togglePermission(code: string) {
    setSelected((prev) => {
      const next = new Set(prev);
      if (next.has(code)) next.delete(code);
      else next.add(code);
      return next;
    });
  }

  async function save() {
    const body = {
      name,
      description,
      permissionCodes: Array.from(selected),
    };

    if (editing) {
      await api.updateRole(editing.id, body);
    } else {
      await api.createRole(body);
    }

    setModalOpen(false);
    await load();
    await refresh();
  }

  async function remove(role: ErpRole) {
    if (role.system) return;
    await api.deleteRole(role.id);
    await load();
    await refresh();
  }

  const catalog = context?.permissionCatalog ?? [];
  const byModule = catalog.reduce<Record<string, typeof catalog>>((acc, p) => {
    (acc[p.module] ??= []).push(p);
    return acc;
  }, {});

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Shield}
        title="Roles & Access"
        subtitle="System and custom roles with granular permissions — admins control who can do what"
        action={
          can('roles.manage') ? (
            <button type="button" onClick={openCreate} className="btn-primary">
              <Plus size={16} />
              Custom role
            </button>
          ) : undefined
        }
      />

      {loading ? (
        <div className="text-gray-500">Loading roles…</div>
      ) : (
        <div className="grid gap-4 lg:grid-cols-2">
          {error && (
            <p className="col-span-full rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-800">
              {error}
            </p>
          )}
          {roles.map((role) => (
            <div key={role.id} className="card">
              <div className="flex items-start justify-between gap-4">
                <div>
                  <div className="flex items-center gap-2">
                    <h3 className="font-display text-lg font-bold text-gray-900">{role.name}</h3>
                    {role.system && <Badge variant="neutral">System</Badge>}
                  </div>
                  <p className="mt-1 text-sm text-gray-500">{role.description ?? role.code}</p>
                  <p className="mt-3 text-xs text-gray-500">{role.permissions.length} permissions</p>
                </div>
                <PermissionGate permission="roles.manage">
                  <div className="flex gap-2">
                    {(!role.system || isOwner) && (
                      <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => openEdit(role)}>
                        Edit
                      </button>
                    )}
                    {!role.system && (
                      <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => remove(role)}>
                        Disable
                      </button>
                    )}
                  </div>
                </PermissionGate>
              </div>
              <div className="mt-4 flex flex-wrap gap-1.5">
                {role.permissions.slice(0, 8).map((p) => (
                  <span key={p} className="rounded-full bg-gray-100 px-2 py-0.5 text-[10px] text-gray-600 ring-1 ring-gray-200">{p}</span>
                ))}
                {role.permissions.length > 8 && (
                  <span className="text-[10px] text-gray-500">+{role.permissions.length - 8} more</span>
                )}
              </div>
            </div>
          ))}
        </div>
      )}

      <Modal open={modalOpen} onClose={() => setModalOpen(false)} title={editing ? `Edit ${editing.name}` : 'New custom role'}>
        <div className="max-h-[70vh] space-y-4 overflow-y-auto">
          {!editing?.system && (
            <FormField label="Role name">
              <Input value={name} onChange={(e) => setName(e.target.value)} />
            </FormField>
          )}
          <FormField label="Description">
            <Textarea value={description} onChange={(e) => setDescription(e.target.value)} rows={2} />
          </FormField>
          <div>
            <p className="label-caps mb-3">Permissions</p>
            {Object.entries(byModule).map(([module, perms]) => (
              <div key={module} className="mb-4">
                <p className="mb-2 text-xs font-bold uppercase tracking-wider text-brand">{module}</p>
                <div className="space-y-2">
                  {perms.map((p) => (
                    <Checkbox
                      key={p.code}
                      boxed
                      checked={selected.has(p.code)}
                      onChange={() => togglePermission(p.code)}
                      disabled={editing?.system && !can('roles.manage')}
                      label={p.label}
                      description={p.code}
                    />
                  ))}
                </div>
              </div>
            ))}
          </div>
          <button type="button" className="btn-primary w-full" onClick={save}>Save role</button>
        </div>
      </Modal>
    </div>
  );
}
