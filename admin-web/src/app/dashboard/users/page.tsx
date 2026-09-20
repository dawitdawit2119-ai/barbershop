'use client';

import { Mail, Plus, UserCheck, Users, UserX } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { Modal } from '@/components/ui/Modal';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { PasswordInput } from '@/components/ui/PasswordInput';
import { Select } from '@/components/ui/Select';
import { Switch } from '@/components/ui/Switch';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import type { AdminBarber, ErpUser } from '@/lib/types';

export default function UsersPage() {
  const { context, refresh } = useErp();
  const [users, setUsers] = useState<ErpUser[]>([]);
  const [loading, setLoading] = useState(true);
  const [modalOpen, setModalOpen] = useState(false);
  const [editing, setEditing] = useState<ErpUser | null>(null);
  const [barbers, setBarbers] = useState<AdminBarber[]>([]);
  const [loadingBarbers, setLoadingBarbers] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sendInvite, setSendInvite] = useState(true);
  const [form, setForm] = useState({
    email: '',
    password: '',
    displayName: '',
    roleId: '',
    branchId: '',
    barberId: '',
  });

  const load = useCallback(async () => {
    setLoading(true);
    try {
      setUsers(await api.erpUsers());
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  async function loadBarbers(branchId: string) {
    if (!branchId) {
      setBarbers([]);
      return;
    }
    setLoadingBarbers(true);
    try {
      setBarbers(await api.adminBarbers(branchId));
    } finally {
      setLoadingBarbers(false);
    }
  }

  function openCreate() {
    setEditing(null);
    setError(null);
    setSendInvite(true);
    const branchId = context?.branches.find((b) => b.active)?.id ?? context?.branches[0]?.id ?? '';
    setForm({
      email: '',
      password: '',
      displayName: '',
      roleId: context?.roles[0]?.id ?? '',
      branchId,
      barberId: '',
    });
    setModalOpen(true);
    void loadBarbers(branchId);
  }

  function openEdit(user: ErpUser) {
    setEditing(user);
    setError(null);
    setSendInvite(false);
    const branchId = user.branchId ?? '';
    setForm({
      email: user.email,
      password: '',
      displayName: user.displayName ?? '',
      roleId: user.roleId ?? context?.roles.find((r) => r.code === user.role)?.id ?? '',
      branchId,
      barberId: user.barberId ?? '',
    });
    setModalOpen(true);
    void loadBarbers(branchId);
  }

  async function save() {
    setError(null);
    const body = {
      email: form.email,
      password: form.password || undefined,
      displayName: form.displayName,
      roleId: form.roleId,
      branchId: form.branchId || undefined,
      barberId: form.barberId || undefined,
      clearBranch: editing ? !form.branchId : undefined,
      clearBarber: editing ? !form.barberId : undefined,
    };

    try {
      if (editing) {
        await api.updateUser(editing.id, body);
      } else if (sendInvite) {
        await api.inviteUser(body);
      } else {
        if (!form.password || form.password.length < 8) {
          setError('Password must be at least 8 characters');
          return;
        }
        await api.createUser(body);
      }

      setModalOpen(false);
      await load();
      await refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not save staff account');
    }
  }

  async function toggleActive(user: ErpUser) {
    await api.updateUser(user.id, { active: !user.active });
    await load();
  }

  async function resendInvite(user: ErpUser) {
    setError(null);
    try {
      await api.resendInvite(user.id);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not resend invite');
    }
  }

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Users}
        title="Staff Accounts"
        subtitle="Invite staff by email or create logins with a password"
        action={
          <PermissionGate permission="users.manage">
            <button type="button" onClick={openCreate} className="btn-primary">
              <Plus size={16} />
              Add staff
            </button>
          </PermissionGate>
        }
      />

      {error && !modalOpen && (
        <p className="mb-4 rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-800">{error}</p>
      )}

      {loading ? (
        <div className="text-gray-500">Loading staff…</div>
      ) : (
        <div className="data-table">
          <table className="w-full text-left text-sm">
            <thead>
              <tr>
                <th>Name</th>
                <th>Email</th>
                <th>Role</th>
                <th>Branch</th>
                <th>Barber</th>
                <th>Status</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {users.map((user) => (
                <tr key={user.id}>
                  <td className="font-semibold text-gray-900">{user.displayName ?? user.email.split('@')[0]}</td>
                  <td className="text-gray-600">{user.email}</td>
                  <td><Badge variant="brand">{user.roleName ?? user.role}</Badge></td>
                  <td className="text-gray-600">{user.branchName ?? '—'}</td>
                  <td className="text-gray-600">{user.barberId ? 'Linked' : '—'}</td>
                  <td className="px-5 py-4">
                    <Badge variant={user.active ? 'success' : 'danger'}>{user.active ? 'Active' : 'Inactive'}</Badge>
                  </td>
                  <td className="px-5 py-4">
                    <PermissionGate permission="users.manage">
                      <div className="flex gap-2">
                        <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => openEdit(user)}>
                          Edit
                        </button>
                        <button
                          type="button"
                          className="btn-secondary !px-3 !py-1.5 text-xs"
                          disabled={!user.active}
                          title="Resend invite email"
                          onClick={() => resendInvite(user)}
                        >
                          <Mail size={14} />
                        </button>
                        <button type="button" className="btn-secondary !px-3 !py-1.5 text-xs" onClick={() => toggleActive(user)}>
                          {user.active ? <UserX size={14} /> : <UserCheck size={14} />}
                        </button>
                      </div>
                    </PermissionGate>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      <Modal open={modalOpen} onClose={() => setModalOpen(false)} title={editing ? 'Edit staff account' : 'New staff account'}>
        <div className="space-y-4">
          {error && <p className="text-sm text-red-600">{error}</p>}
          {!editing && (
            <FormField label="Email">
              <Input
                type="email"
                value={form.email}
                onChange={(e) => setForm({ ...form, email: e.target.value })}
              />
            </FormField>
          )}
          <FormField label="Display name">
            <Input
              value={form.displayName}
              onChange={(e) => setForm({ ...form, displayName: e.target.value })}
            />
          </FormField>
          {!editing && (
            <Switch
              checked={sendInvite}
              onChange={setSendInvite}
              label="Email invite to set password"
            />
          )}
          {(editing || !sendInvite) && (
            <FormField label={editing ? 'New password (optional)' : 'Password'}>
              <PasswordInput
                value={form.password}
                onChange={(password) => setForm({ ...form, password })}
                autoComplete="new-password"
              />
            </FormField>
          )}
          {!editing && sendInvite && (
            <p className="flex items-start gap-2 text-xs text-gray-500">
              <Mail size={14} className="mt-0.5 shrink-0" />
              Staff will receive an email with a link to set their own password.
            </p>
          )}
          <FormField label="Role">
            <Select
              value={form.roleId}
              onChange={(roleId) => setForm({ ...form, roleId })}
              options={(context?.roles ?? []).map((r) => ({ value: r.id, label: r.name }))}
              placeholder="Select role"
            />
          </FormField>
          <FormField label="Branch">
            <Select
              value={form.branchId}
              onChange={(branchId) => {
                setForm({ ...form, branchId, barberId: '' });
                void loadBarbers(branchId);
              }}
              options={[
                { value: '', label: 'No branch' },
                ...(context?.branches ?? []).map((b) => ({
                  value: b.id,
                  label: b.active ? b.name : `${b.name} (inactive)`,
                  hint: b.area,
                })),
              ]}
              placeholder="No branch"
            />
          </FormField>
          {form.branchId && (
            <FormField label="Link barber profile">
              <Select
                value={form.barberId}
                onChange={(barberId) => setForm({ ...form, barberId })}
                options={[
                  { value: '', label: loadingBarbers ? 'Loading…' : 'No barber link' },
                  ...barbers.map((b) => ({ value: b.id, label: b.fullName })),
                ]}
                placeholder="No barber link"
              />
            </FormField>
          )}
          <button type="button" className="btn-primary w-full" onClick={save}>
            {editing ? 'Save changes' : sendInvite ? 'Send invite' : 'Create account'}
          </button>
        </div>
      </Modal>
    </div>
  );
}
