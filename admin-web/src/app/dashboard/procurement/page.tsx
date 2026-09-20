'use client';

import { Package, Phone, Plus, Truck } from 'lucide-react';
import { useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { useFetch } from '@/hooks/useFetch';
import { useErp } from '@/contexts/ErpContext';
import type { InventoryItem } from '@/lib/types';

type PoLine = { inventoryItemId: string; quantity: number; unitCostEtb: number };

export default function ProcurementPage() {
  const { selectedBranchId } = useErp();
  const [receiving, setReceiving] = useState<string | null>(null);
  const [supplierName, setSupplierName] = useState('');
  const [supplierPhone, setSupplierPhone] = useState('');
  const [poSupplierId, setPoSupplierId] = useState('');
  const [poLines, setPoLines] = useState<PoLine[]>([{ inventoryItemId: '', quantity: 1, unitCostEtb: 0 }]);
  const [creatingPo, setCreatingPo] = useState(false);

  const { data, loading, reload } = useFetch(
    () => Promise.all([api.suppliers(), api.purchaseOrders()]).then(([suppliers, orders]) => ({ suppliers, orders })),
    [],
  );

  const { data: inventory } = useFetch(
    () => (selectedBranchId ? api.inventory(selectedBranchId) : Promise.resolve([] as InventoryItem[])),
    [selectedBranchId],
  );

  async function addSupplier() {
    if (!supplierName.trim() || !supplierPhone.trim()) return;
    await api.createSupplier({ name: supplierName.trim(), phone: supplierPhone.trim() });
    setSupplierName('');
    setSupplierPhone('');
    reload();
  }

  async function receive(id: string) {
    setReceiving(id);
    try {
      await api.receivePO(id);
      reload();
    } finally {
      setReceiving(null);
    }
  }

  function updateLine(index: number, patch: Partial<PoLine>) {
    setPoLines((lines) => lines.map((line, i) => (i === index ? { ...line, ...patch } : line)));
  }

  async function submitPo() {
    if (!selectedBranchId || !poSupplierId || poLines.every((l) => !l.inventoryItemId)) return;
    setCreatingPo(true);
    try {
      await api.createMultiLinePO({
        branchId: selectedBranchId,
        supplierId: poSupplierId,
        lines: poLines.filter((l) => l.inventoryItemId && l.quantity > 0),
      });
      setPoLines([{ inventoryItemId: '', quantity: 1, unitCostEtb: 0 }]);
      reload();
    } finally {
      setCreatingPo(false);
    }
  }

  if (loading || !data) return <LoadingGrid cards={2} variant="bento" />;

  const pendingOrders = data.orders.filter((o) => o.status === 'ORDERED').length;

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Package}
        title="Procurement"
        subtitle="Suppliers, multi-line purchase orders, and receive stock"
        badge={pendingOrders > 0 ? <Badge variant="warning">{pendingOrders} to receive</Badge> : undefined}
      />

      <section className="mb-10">
        <h2 className="label-caps mb-4">Suppliers</h2>
        <div className="card mb-4 flex flex-wrap gap-3">
          <input
            className="rounded-xl border border-gray-200 px-3 py-2 text-sm"
            placeholder="Supplier name"
            value={supplierName}
            onChange={(e) => setSupplierName(e.target.value)}
          />
          <input
            className="rounded-xl border border-gray-200 px-3 py-2 text-sm"
            placeholder="Phone"
            value={supplierPhone}
            onChange={(e) => setSupplierPhone(e.target.value)}
          />
          <button type="button" className="btn-primary !px-4 !py-2 text-sm" onClick={addSupplier}>
            Add supplier
          </button>
        </div>
        <div className="flex flex-wrap gap-3">
          {data.suppliers.map((s) => (
            <div key={s.id} className="inline-flex items-center gap-3 rounded-full border border-gray-200 bg-white px-5 py-3 shadow-sm">
              <div className="flex h-9 w-9 items-center justify-center rounded-full bg-amber-50 text-brand-dark ring-1 ring-amber-200/60">
                <Phone size={16} />
              </div>
              <div>
                <p className="font-semibold text-gray-900">{s.name}</p>
                <p className="text-xs text-gray-500">{s.phone}</p>
              </div>
            </div>
          ))}
        </div>
      </section>

      <section className="mb-10">
        <h2 className="label-caps mb-4">Create purchase order</h2>
        <div className="card space-y-4">
          <select
            className="w-full max-w-md rounded-xl border border-gray-200 px-3 py-2 text-sm"
            value={poSupplierId}
            onChange={(e) => setPoSupplierId(e.target.value)}
          >
            <option value="">Select supplier</option>
            {data.suppliers.map((s) => (
              <option key={s.id} value={s.id}>{s.name}</option>
            ))}
          </select>
          {poLines.map((line, index) => (
            <div key={index} className="flex flex-wrap gap-3">
              <select
                className="min-w-[200px] flex-1 rounded-xl border border-gray-200 px-3 py-2 text-sm"
                value={line.inventoryItemId}
                onChange={(e) => updateLine(index, { inventoryItemId: e.target.value })}
              >
                <option value="">Inventory item</option>
                {(inventory ?? []).map((item) => (
                  <option key={item.id} value={item.id}>{item.name}</option>
                ))}
              </select>
              <input
                type="number"
                min={1}
                className="w-24 rounded-xl border border-gray-200 px-3 py-2 text-sm"
                value={line.quantity}
                onChange={(e) => updateLine(index, { quantity: Number(e.target.value) })}
              />
              <input
                type="number"
                min={0}
                step="0.01"
                className="w-32 rounded-xl border border-gray-200 px-3 py-2 text-sm"
                placeholder="Unit ETB"
                value={line.unitCostEtb || ''}
                onChange={(e) => updateLine(index, { unitCostEtb: Number(e.target.value) })}
              />
            </div>
          ))}
          <div className="flex gap-3">
            <button
              type="button"
              className="btn-secondary !px-4 !py-2 text-sm"
              onClick={() => setPoLines((lines) => [...lines, { inventoryItemId: '', quantity: 1, unitCostEtb: 0 }])}
            >
              <Plus size={16} className="inline mr-1" />
              Add line
            </button>
            <button
              type="button"
              className="btn-primary !px-4 !py-2 text-sm"
              disabled={creatingPo || !selectedBranchId}
              onClick={submitPo}
            >
              {creatingPo ? 'Creating…' : 'Create PO'}
            </button>
          </div>
        </div>
      </section>

      <section>
        <h2 className="page-section-title mb-5 flex items-center gap-2">
          <Truck size={20} className="text-brand-dark" />
          Purchase order timeline
        </h2>
        <div className="relative space-y-0 pl-8">
          <div className="absolute bottom-4 left-[15px] top-2 w-px bg-gray-200" />
          {data.orders.map((o, i) => (
            <div key={o.id} className="relative pb-6 animate-slide-up">
              <div
                className={`absolute -left-8 top-5 h-3.5 w-3.5 rounded-full ring-4 ring-[#f4f5f7] ${
                  o.status === 'RECEIVED' ? 'bg-emerald-500' : o.status === 'ORDERED' ? 'bg-brand' : 'bg-gray-400'
                }`}
              />
              <div className="card">
                <div className="flex flex-wrap items-center justify-between gap-4">
                  <div>
                    <p className="label-caps">Order #{i + 1}</p>
                    <p className="mt-1 text-sm text-gray-600">
                      {o.lines?.length
                        ? `${o.lines.length} line(s)`
                        : `${o.quantityOrdered ?? 0} units @ ${(o.unitCostEtb ?? 0).toLocaleString()} ETB`}
                    </p>
                    <p className="mt-2 font-display text-2xl font-extrabold text-brand-dark">
                      {o.totalCostEtb.toLocaleString()} ETB
                    </p>
                  </div>
                  <div className="flex items-center gap-3">
                    <Badge variant={o.status === 'ORDERED' ? 'warning' : o.status === 'RECEIVED' ? 'success' : 'neutral'}>
                      {o.status}
                    </Badge>
                    {o.status === 'ORDERED' && (
                      <button
                        type="button"
                        disabled={receiving === o.id}
                        onClick={() => receive(o.id)}
                        className="btn-success"
                      >
                        {receiving === o.id ? 'Receiving…' : 'Mark received'}
                      </button>
                    )}
                  </div>
                </div>
              </div>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
}
