'use client';

import { Boxes, Plus } from 'lucide-react';
import { useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { Modal } from '@/components/ui/Modal';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { PermissionGate } from '@/components/PermissionGate';
import { useErp } from '@/contexts/ErpContext';
import { useFetch } from '@/hooks/useFetch';
import type { InventoryItem } from '@/lib/types';

export default function InventoryPage() {
  const { selectedBranchId, can } = useErp();
  const [editing, setEditing] = useState<InventoryItem | null>(null);
  const [creating, setCreating] = useState(false);
  const [quantity, setQuantity] = useState(0);
  const [minThreshold, setMinThreshold] = useState(5);
  const [priceEtb, setPriceEtb] = useState(0);
  const [createForm, setCreateForm] = useState({
    name: '',
    category: 'PRODUCT',
    quantity: 10,
    unit: 'pcs',
    minThreshold: 5,
    priceEtb: 100,
  });

  const { data, loading, reload } = useFetch(
    () => (selectedBranchId ? api.inventory(selectedBranchId) : Promise.resolve([])),
    [selectedBranchId],
  );

  async function saveStock() {
    if (!editing) return;
    await api.updateInventoryItem(editing.id, { quantity, minThreshold, priceEtb });
    setEditing(null);
    reload();
  }

  async function createItem() {
    if (!selectedBranchId || !createForm.name.trim()) return;
    await api.createInventoryItem(selectedBranchId, createForm);
    setCreating(false);
    setCreateForm({
      name: '',
      category: 'PRODUCT',
      quantity: 10,
      unit: 'pcs',
      minThreshold: 5,
      priceEtb: 100,
    });
    reload();
  }

  if (!selectedBranchId) return <div className="card text-gray-500">Select a branch to view inventory.</div>;
  if (loading) return <LoadingGrid cards={3} variant="bento" />;

  const items = data ?? [];

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={Boxes}
        title="Inventory"
        subtitle="Stock levels for the selected branch — create and adjust when permitted"
        action={
          can('inventory.manage') ? (
            <button type="button" className="btn-primary" onClick={() => setCreating(true)}>
              <Plus size={16} />
              Add item
            </button>
          ) : undefined
        }
      />

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
        {items.map((item) => {
          const threshold = item.minThreshold ?? item.lowStockThreshold ?? 0;
          const low = item.lowStock ?? item.quantity <= threshold;
          return (
            <div key={item.id} className={`card ${low ? 'border-amber-300 bg-amber-50/50' : ''}`}>
              <div className="flex items-start justify-between">
                <div>
                  <p className="font-display text-lg font-bold text-gray-900">{item.name}</p>
                  {item.category && <p className="text-xs text-gray-500">{item.category}</p>}
                </div>
                {low && <Badge variant="warning">Low stock</Badge>}
              </div>
              <p className="mt-4 font-display text-3xl font-extrabold text-gray-900">
                {item.quantity} <span className="text-base font-medium text-gray-500">{item.unit}</span>
              </p>
              <p className="text-xs text-gray-500">
                Threshold {threshold}
                {item.priceEtb != null ? ` · ${item.priceEtb.toLocaleString()} ETB` : ''}
              </p>
              <PermissionGate permission="inventory.manage">
                <button
                  type="button"
                  className="btn-secondary mt-4 !px-3 !py-1.5 text-xs"
                  onClick={() => {
                    setEditing(item);
                    setQuantity(item.quantity);
                    setMinThreshold(threshold);
                    setPriceEtb(item.priceEtb ?? 0);
                  }}
                >
                  Adjust stock
                </button>
              </PermissionGate>
            </div>
          );
        })}
      </div>

      <Modal
        open={!!editing}
        onClose={() => setEditing(null)}
        title={editing ? `Adjust ${editing.name}` : 'Adjust stock'}
      >
        <div className="space-y-4">
          <FormField label={`Quantity (${editing?.unit ?? 'units'})`}>
            <Input
              type="number"
              min={0}
              value={quantity}
              onChange={(e) => setQuantity(Number(e.target.value))}
            />
          </FormField>
          <FormField label="Min threshold">
            <Input
              type="number"
              min={0}
              value={minThreshold}
              onChange={(e) => setMinThreshold(Number(e.target.value))}
            />
          </FormField>
          <FormField label="Price (ETB)">
            <Input
              type="number"
              min={0}
              value={priceEtb}
              onChange={(e) => setPriceEtb(Number(e.target.value))}
            />
          </FormField>
          <div className="flex gap-3">
            <button type="button" className="btn-brand flex-1" onClick={saveStock}>Save</button>
            <button type="button" className="btn-secondary flex-1" onClick={() => setEditing(null)}>Cancel</button>
          </div>
        </div>
      </Modal>

      <Modal open={creating} onClose={() => setCreating(false)} title="New inventory item">
        <div className="space-y-4">
          <FormField label="Name">
            <Input value={createForm.name} onChange={(e) => setCreateForm({ ...createForm, name: e.target.value })} />
          </FormField>
          <FormField label="Category">
            <Select
              value={createForm.category}
              onChange={(category) => setCreateForm({ ...createForm, category })}
              options={[
                { value: 'PRODUCT', label: 'Product' },
                { value: 'CONSUMABLE', label: 'Consumable' },
              ]}
            />
          </FormField>
          <FormField label="Quantity">
            <Input
              type="number"
              min={0}
              value={createForm.quantity}
              onChange={(e) => setCreateForm({ ...createForm, quantity: Number(e.target.value) })}
            />
          </FormField>
          <FormField label="Unit">
            <Input value={createForm.unit} onChange={(e) => setCreateForm({ ...createForm, unit: e.target.value })} />
          </FormField>
          <FormField label="Min threshold">
            <Input
              type="number"
              min={0}
              value={createForm.minThreshold}
              onChange={(e) => setCreateForm({ ...createForm, minThreshold: Number(e.target.value) })}
            />
          </FormField>
          <FormField label="Price (ETB)">
            <Input
              type="number"
              min={0}
              value={createForm.priceEtb}
              onChange={(e) => setCreateForm({ ...createForm, priceEtb: Number(e.target.value) })}
            />
          </FormField>
          <button type="button" className="btn-brand w-full" onClick={createItem}>Create item</button>
        </div>
      </Modal>
    </div>
  );
}
