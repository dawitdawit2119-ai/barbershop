'use client';

import { MapPin } from 'lucide-react';
import { Select } from '@/components/ui/Select';
import { useErp } from '@/contexts/ErpContext';

export function BranchSelector() {
  const { context, selectedBranchId, setSelectedBranchId } = useErp();
  const branches = (context?.branches ?? []).filter((b) => b.active);

  if (branches.length === 0) return null;

  const selected = branches.find((b) => b.id === selectedBranchId);
  const options = branches.map((b) => ({
    value: b.id,
    label: b.name,
    hint: b.area,
  }));

  return (
    <div className="branch-pill relative inline-flex items-center gap-2.5 rounded-full py-2 pl-3 pr-4">
      <span className="flex h-8 w-8 items-center justify-center rounded-full bg-amber-50 text-brand-dark ring-1 ring-amber-200/60">
        <MapPin size={14} />
      </span>
      <div className="text-left">
        <p className="text-[10px] font-semibold uppercase tracking-wider text-gray-500">
          {branches.length === 1 ? 'Branch' : 'Active branch'}
        </p>
        {branches.length === 1 ? (
          <p className="text-sm font-bold leading-tight text-gray-900">{branches[0].name}</p>
        ) : (
          <Select
            value={selectedBranchId ?? ''}
            onChange={setSelectedBranchId}
            options={options}
            variant="ghost"
            size="sm"
            className="min-w-[8rem]"
          />
        )}
      </div>
      {selected && branches.length > 1 && (
        <span className="absolute -right-0.5 -top-0.5 h-2.5 w-2.5 rounded-full bg-brand ring-2 ring-white" />
      )}
    </div>
  );
}
