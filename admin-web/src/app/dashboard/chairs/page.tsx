'use client';

import { Armchair } from 'lucide-react';
import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { useFetch } from '@/hooks/useFetch';
import type { ChairDto, ShiftTemplate } from '@/lib/types';

export default function ChairsPage() {
  const { data: context } = useFetch(() => api.erpContext(), []);
  const branches = context?.branches ?? [];
  const [branchId, setBranchId] = useState('');
  const [barberId, setBarberId] = useState('');
  const [util, setUtil] = useState<{ utilizationPercent: number; chairs: ChairDto[]; occupiedChairs: number; totalChairs: number } | null>(null);
  const [templates, setTemplates] = useState<ShiftTemplate[]>([]);
  const [barbers, setBarbers] = useState<Array<{ id: string; fullName: string }>>([]);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!branchId && branches[0]) setBranchId(branches[0].id);
  }, [branches, branchId]);

  useEffect(() => {
    if (!branchId) return;
    setLoading(true);
    Promise.all([
      api.branchUtilization(branchId),
      api.shiftTemplates(branchId),
      api.adminBarbers(branchId),
    ])
      .then(([u, t, b]) => {
        setUtil(u);
        setTemplates(t);
        setBarbers(b.map((x) => ({ id: x.id, fullName: x.fullName })));
        if (b[0]) setBarberId(b[0].id);
      })
      .finally(() => setLoading(false));
  }, [branchId]);

  async function reload() {
    if (!branchId) return;
    const [u, t] = await Promise.all([api.branchUtilization(branchId), api.shiftTemplates(branchId)]);
    setUtil(u);
    setTemplates(t);
  }

  async function assign(chair: ChairDto) {
    if (!barberId) return;
    await api.assignChair(chair.id, barberId);
    await reload();
  }

  async function unassign(chair: ChairDto) {
    await api.unassignChair(chair.id);
    await reload();
  }

  async function applyTemplate(templateId: string) {
    if (!barberId) return;
    await api.applyShiftTemplate(templateId, barberId);
    alert('Shift template applied to barber weekly schedule');
  }

  if (!context) return <LoadingGrid cards={2} variant="bento" />;

  return (
    <div className="animate-fade-in space-y-6">
      <PageHeader
        icon={Armchair}
        title="Chairs & shifts"
        subtitle="Chair inventory, assignments, and shift templates"
      />

      <div className="flex flex-wrap gap-3">
        <select className="rounded-xl border border-gray-200 px-3 py-2 text-sm" value={branchId} onChange={(e) => setBranchId(e.target.value)}>
          {branches.map((b) => (
            <option key={b.id} value={b.id}>{b.name}</option>
          ))}
        </select>
        <select className="rounded-xl border border-gray-200 px-3 py-2 text-sm" value={barberId} onChange={(e) => setBarberId(e.target.value)}>
          {barbers.map((b) => (
            <option key={b.id} value={b.id}>{b.fullName}</option>
          ))}
        </select>
      </div>

      {loading || !util ? (
        <LoadingGrid cards={2} variant="bento" />
      ) : (
        <>
          <div className="grid gap-4 sm:grid-cols-3">
            <div className="card">
              <p className="label-caps">Total chairs</p>
              <p className="mt-1 text-2xl font-bold">{util.totalChairs}</p>
            </div>
            <div className="card">
              <p className="label-caps">Occupied</p>
              <p className="mt-1 text-2xl font-bold">{util.occupiedChairs}</p>
            </div>
            <div className="card">
              <p className="label-caps">Utilization</p>
              <p className="mt-1 text-2xl font-bold">{util.utilizationPercent}%</p>
            </div>
          </div>

          <div className="card overflow-x-auto">
            <h2 className="mb-4 font-display text-lg font-bold">Floor chairs</h2>
            <table className="w-full min-w-[640px] text-left text-sm">
              <thead>
                <tr className="border-b text-gray-500">
                  <th className="py-2 pr-4">Chair</th>
                  <th className="py-2 pr-4">Status</th>
                  <th className="py-2 pr-4">Barber</th>
                  <th className="py-2 pr-4">Customer</th>
                  <th className="py-2">Actions</th>
                </tr>
              </thead>
              <tbody>
                {util.chairs.map((chair) => (
                  <tr key={chair.id} className="border-b border-gray-100">
                    <td className="py-3 pr-4 font-semibold">{chair.label}</td>
                    <td className="py-3 pr-4"><Badge>{chair.status}</Badge></td>
                    <td className="py-3 pr-4">{chair.assignedBarberName ?? '—'}</td>
                    <td className="py-3 pr-4">{chair.currentCustomerName ?? '—'}</td>
                    <td className="py-3">
                      {chair.assignedBarberId ? (
                        <button type="button" className="text-sm font-semibold text-brand-dark hover:underline" onClick={() => unassign(chair)}>Unassign</button>
                      ) : (
                        <button type="button" className="text-sm font-semibold text-brand-dark hover:underline" onClick={() => assign(chair)}>Assign selected barber</button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="card">
            <h2 className="mb-4 font-display text-lg font-bold">Shift templates</h2>
            <ul className="space-y-3 text-sm">
              {templates.map((t) => (
                <li key={t.id} className="flex items-center justify-between border-b border-gray-100 py-2">
                  <span>
                    <span className="font-semibold">{t.name}</span>
                    <span className="ml-2 text-gray-500">{t.startTime?.slice(0, 5)} – {t.endTime?.slice(0, 5)}</span>
                  </span>
                  <button type="button" className="btn-secondary" onClick={() => applyTemplate(t.id)}>
                    Apply to barber
                  </button>
                </li>
              ))}
              {templates.length === 0 && <li className="text-gray-500">No templates for this branch.</li>}
            </ul>
          </div>
        </>
      )}
    </div>
  );
}
