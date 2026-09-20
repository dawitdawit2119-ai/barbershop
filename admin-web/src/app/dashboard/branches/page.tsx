'use client';

import { Building2, Plus } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { Modal } from '@/components/ui/Modal';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { Switch } from '@/components/ui/Switch';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import type { ErpBranch } from '@/lib/types';

export default function BranchesPage() {
  const { refresh, can, context } = useErp();
  const sub = context?.subscription;
  const atBranchLimit = sub != null && sub.activeBranches >= sub.maxBranches;
  const [branches, setBranches] = useState<ErpBranch[]>([]);
  const [loading, setLoading] = useState(true);
  const [modalOpen, setModalOpen] = useState(false);
  const [editing, setEditing] = useState<ErpBranch | null>(null);
  const [form, setForm] = useState({
    name: '',
    area: '',
    locationCity: 'Addis Ababa',
    chairsCount: 4,
    active: true,
    latitude: '',
    longitude: '',
  });

  const load = useCallback(async () => {
    setLoading(true);
    try {
      setBranches(await api.erpBranches());
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  function openCreate() {
    setEditing(null);
    setForm({
      name: '',
      area: '',
      locationCity: 'Addis Ababa',
      chairsCount: 4,
      active: true,
      latitude: '',
      longitude: '',
    });
    setModalOpen(true);
  }

  function openEdit(branch: ErpBranch) {
    setEditing(branch);
    setForm({
      name: branch.name,
      area: branch.area,
      locationCity: branch.locationCity,
      chairsCount: branch.chairsCount,
      active: branch.active,
      latitude: branch.latitude != null ? String(branch.latitude) : '',
      longitude: branch.longitude != null ? String(branch.longitude) : '',
    });
    setModalOpen(true);
  }

  async function save() {
    const latitude = form.latitude.trim() === '' ? undefined : Number(form.latitude);
    const longitude = form.longitude.trim() === '' ? undefined : Number(form.longitude);
    const clearCoordinates = editing
      ? form.latitude.trim() === '' && form.longitude.trim() === ''
      : false;

    const body = {
      name: form.name,
      area: form.area,
      locationCity: form.locationCity,
      chairsCount: form.chairsCount,
      active: form.active,
      latitude,
      longitude,
      clearCoordinates: clearCoordinates || undefined,
    };

    if (editing) {
      await api.updateBranch(editing.id, body);
    } else {
      await api.createBranch(body);
    }
    setModalOpen(false);
    await load();
    await refresh();
  }

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Building2}
        title="Branches"
        subtitle="Manage every location — chairs, areas, coordinates, and activation"
        action={
          can('branches.manage') ? (
            <button type="button" onClick={openCreate} className="btn-brand" disabled={atBranchLimit}>
              <Plus size={16} />
              Add branch
            </button>
          ) : undefined
        }
      />

      {atBranchLimit && (
        <p className="mb-4 rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-800">
          Branch limit reached ({sub?.activeBranches}/{sub?.maxBranches} on {sub?.planName}). Upgrade in Billing to add more locations.
        </p>
      )}

      {loading ? (
        <div className="text-gray-500">Loading branches…</div>
      ) : (
        <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
          {branches.map((branch) => (
            <div key={branch.id} className="card">
              <div className="flex items-start justify-between">
                <div>
                  <h3 className="font-display text-xl font-bold text-gray-900">{branch.name}</h3>
                  <p className="text-sm text-gray-500">{branch.area} · {branch.locationCity}</p>
                </div>
                <Badge variant={branch.active ? 'success' : 'danger'}>{branch.active ? 'Active' : 'Inactive'}</Badge>
              </div>
              <p className="mt-4 text-sm text-gray-600">{branch.chairsCount} chairs</p>
              {branch.latitude != null && branch.longitude != null && (
                <p className="mt-1 text-xs text-gray-500">
                  {branch.latitude.toFixed(4)}, {branch.longitude.toFixed(4)}
                </p>
              )}
              <PermissionGate permission="branches.manage">
                <button type="button" className="btn-secondary mt-4" onClick={() => openEdit(branch)}>
                  Edit branch
                </button>
              </PermissionGate>
            </div>
          ))}
        </div>
      )}

      <Modal open={modalOpen} onClose={() => setModalOpen(false)} title={editing ? 'Edit branch' : 'New branch'}>
        <div className="space-y-4">
          <FormField label="Name">
            <Input value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} />
          </FormField>
          <FormField label="Area">
            <Input value={form.area} onChange={(e) => setForm({ ...form, area: e.target.value })} />
          </FormField>
          <FormField label="City">
            <Input value={form.locationCity} onChange={(e) => setForm({ ...form, locationCity: e.target.value })} />
          </FormField>
          <FormField label="Chairs">
            <Input
              type="number"
              min={1}
              value={form.chairsCount}
              onChange={(e) => setForm({ ...form, chairsCount: Number(e.target.value) })}
            />
          </FormField>
          <FormField label="Latitude (optional)">
            <Input
              type="number"
              step="any"
              value={form.latitude}
              onChange={(e) => setForm({ ...form, latitude: e.target.value })}
            />
          </FormField>
          <FormField label="Longitude (optional)">
            <Input
              type="number"
              step="any"
              value={form.longitude}
              onChange={(e) => setForm({ ...form, longitude: e.target.value })}
            />
          </FormField>
          {editing && (
            <Switch
              checked={form.active}
              onChange={(active) => setForm({ ...form, active })}
              label="Active"
            />
          )}
          <button type="button" className="btn-brand w-full" onClick={save}>Save branch</button>
        </div>
      </Modal>
    </div>
  );
}
