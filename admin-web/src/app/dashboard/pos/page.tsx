'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { ArrowDownCircle, ArrowUpCircle, Lock, RefreshCw, ShoppingCart, Wallet } from 'lucide-react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { FormField } from '@/components/ui/FormField';
import { Input } from '@/components/ui/Input';
import { LoadingGrid } from '@/components/ui/LoadingGrid';
import { Modal } from '@/components/ui/Modal';
import { PermissionGate } from '@/components/PermissionGate';
import { Select } from '@/components/ui/Select';
import { useErp } from '@/contexts/ErpContext';
import type { AdminBarber, CashDrawerStatus, CustomerProfile, InventoryItem } from '@/lib/types';

function fmt(n: number) {
  return n.toLocaleString(undefined, { maximumFractionDigits: 2 });
}

function isDrawer(v: CashDrawerStatus | { open: false } | null): v is CashDrawerStatus {
  return !!v && 'id' in v && typeof (v as CashDrawerStatus).id === 'string';
}

export default function PosPage() {
  const { selectedBranchId } = useErp();
  const [barbers, setBarbers] = useState<AdminBarber[]>([]);
  const [customers, setCustomers] = useState<CustomerProfile[]>([]);
  const [products, setProducts] = useState<InventoryItem[]>([]);
  const [drawer, setDrawer] = useState<CashDrawerStatus | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const [drawerOpen, setDrawerOpen] = useState(false);
  const [openingBalance, setOpeningBalance] = useState('500');

  const [closeOpen, setCloseOpen] = useState(false);
  const [actualCount, setActualCount] = useState('');
  const [closeNotes, setCloseNotes] = useState('');
  const [closeResult, setCloseResult] = useState<CashDrawerStatus | null>(null);

  const [movementOpen, setMovementOpen] = useState<'in' | 'out' | null>(null);
  const [movementAmount, setMovementAmount] = useState('');
  const [movementReason, setMovementReason] = useState('');

  const [saleOpen, setSaleOpen] = useState(false);
  const [customerId, setCustomerId] = useState('');
  const [barberId, setBarberId] = useState('');
  const [serviceAmount, setServiceAmount] = useState('0');
  const [paymentMethod, setPaymentMethod] = useState('CASH');
  const [selectedProducts, setSelectedProducts] = useState<Record<string, number>>({});

  const load = useCallback(async () => {
    if (!selectedBranchId) return;
    setLoading(true);
    setError(null);
    try {
      const [barberList, customerList, inventory, current] = await Promise.all([
        api.adminBarbers(selectedBranchId),
        api.crmCustomers(),
        api.inventory(selectedBranchId),
        api.currentCashDrawer(selectedBranchId),
      ]);
      setBarbers(barberList);
      setCustomers(customerList);
      setProducts(
        inventory.filter(
          (i) => (i.category ?? '').toUpperCase() === 'PRODUCT' && i.quantity > 0,
        ),
      );
      setBarberId((prev) => prev || barberList[0]?.id || '');
      setCustomerId((prev) => prev || customerList[0]?.id || '');
      setDrawer(isDrawer(current) ? current : null);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load POS data');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId]);

  useEffect(() => {
    load();
  }, [load]);

  const productTotal = useMemo(() => {
    let total = 0;
    for (const [id, qty] of Object.entries(selectedProducts)) {
      const item = products.find((p) => p.id === id);
      if (item) total += (item.priceEtb ?? 0) * qty;
    }
    return total;
  }, [products, selectedProducts]);

  function setQty(id: string, qty: number, max: number) {
    setSelectedProducts((prev) => {
      const next = { ...prev };
      if (qty <= 0) delete next[id];
      else next[id] = Math.min(qty, max);
      return next;
    });
  }

  async function openDrawer() {
    if (!selectedBranchId) return;
    setBusy(true);
    setError(null);
    try {
      const opened = await api.openCashDrawer({
        branchId: selectedBranchId,
        openingBalanceEtb: Number(openingBalance) || 0,
      });
      setDrawer(opened);
      setDrawerOpen(false);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not open drawer');
    } finally {
      setBusy(false);
    }
  }

  async function submitMovement() {
    if (!drawer) return;
    setBusy(true);
    setError(null);
    try {
      const body = {
        amountEtb: Number(movementAmount) || 0,
        reason: movementReason.trim() || undefined,
      };
      const next =
        movementOpen === 'in'
          ? await api.cashDrawerIn(drawer.id, body)
          : await api.cashDrawerOut(drawer.id, body);
      setDrawer(next);
      setMovementOpen(null);
      setMovementAmount('');
      setMovementReason('');
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Cash movement failed');
    } finally {
      setBusy(false);
    }
  }

  async function closeDrawer() {
    if (!drawer || !selectedBranchId) return;
    setBusy(true);
    setError(null);
    try {
      const closed = await api.closeCashDrawer({
        drawerId: drawer.id,
        branchId: selectedBranchId,
        actualCountEtb: Number(actualCount) || 0,
        notes: closeNotes.trim() || undefined,
      });
      setCloseResult(closed);
      setDrawer(null);
      setCloseOpen(false);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not close drawer');
    } finally {
      setBusy(false);
    }
  }

  async function submitSale() {
    if (!selectedBranchId || !customerId || !barberId) {
      setError('Customer and barber are required');
      return;
    }
    setBusy(true);
    setError(null);
    try {
      const items = Object.entries(selectedProducts).map(([inventoryItemId, quantity]) => ({
        inventoryItemId,
        quantity,
      }));
      await api.posCheckout({
        branchId: selectedBranchId,
        customerId,
        barberId,
        subtotal: Number(serviceAmount) || 0,
        paymentMethod,
        items: items.length ? items : undefined,
      });
      setSaleOpen(false);
      setSelectedProducts({});
      setServiceAmount('0');
      await load();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Checkout failed');
    } finally {
      setBusy(false);
    }
  }

  if (!selectedBranchId) {
    return <div className="card text-gray-500">Select a branch to use POS.</div>;
  }
  if (loading) return <LoadingGrid cards={2} variant="bento" />;

  const open = drawer?.status === 'OPEN';

  return (
    <div className="animate-fade-in">
      <PageHeader
        icon={ShoppingCart}
        title="Point of Sale"
        subtitle="Open the till, ring sales, cash in/out, then reconcile and close"
        badge={<Badge variant="info">{products.length} products</Badge>}
        action={
          <div className="flex flex-wrap gap-2">
            <button type="button" onClick={load} className="btn-secondary">
              <RefreshCw size={16} />
              Refresh
            </button>
            <PermissionGate permission={['pos.drawer', 'payments.view']}>
              {!open ? (
                <button type="button" className="btn-secondary" onClick={() => setDrawerOpen(true)}>
                  <Wallet size={16} />
                  Open drawer
                </button>
              ) : (
                <>
                  <button
                    type="button"
                    className="btn-secondary"
                    onClick={() => {
                      setMovementAmount('');
                      setMovementReason('');
                      setMovementOpen('in');
                    }}
                  >
                    <ArrowDownCircle size={16} />
                    Cash in
                  </button>
                  <button
                    type="button"
                    className="btn-secondary"
                    onClick={() => {
                      setMovementAmount('');
                      setMovementReason('');
                      setMovementOpen('out');
                    }}
                  >
                    <ArrowUpCircle size={16} />
                    Cash out
                  </button>
                  <button
                    type="button"
                    className="btn-secondary"
                    onClick={() => {
                      setActualCount(String(drawer.expectedCashEtb ?? ''));
                      setCloseNotes('');
                      setCloseOpen(true);
                    }}
                  >
                    <Lock size={16} />
                    Close drawer
                  </button>
                </>
              )}
            </PermissionGate>
            <PermissionGate permission={['pos.checkout', 'payments.view']}>
              <button
                type="button"
                className="btn-primary"
                onClick={() => {
                  setSelectedProducts({});
                  setServiceAmount('0');
                  setPaymentMethod('CASH');
                  setSaleOpen(true);
                }}
              >
                <ShoppingCart size={16} />
                New sale
              </button>
            </PermissionGate>
          </div>
        }
      />

      {error && (
        <div className="mb-4 rounded-2xl border border-rose-200 bg-rose-50 px-4 py-3 text-sm text-rose-700">
          {error}
        </div>
      )}

      {closeResult && (
        <div className="mb-4 rounded-2xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800">
          Drawer closed · Expected {fmt(closeResult.expectedCashEtb)} ETB · Actual{' '}
          {fmt(closeResult.actualCashEtb ?? 0)} ETB · Variance{' '}
          {fmt(closeResult.varianceEtb ?? 0)} ETB
          {closeResult.closedByName ? ` · by ${closeResult.closedByName}` : ''}
          {closeResult.closedAt ? ` · ${new Date(closeResult.closedAt).toLocaleString()}` : ''}
          <button
            type="button"
            className="ml-3 underline"
            onClick={() => setCloseResult(null)}
          >
            Dismiss
          </button>
        </div>
      )}

      {open && drawer ? (
        <div className="card mb-6 !p-5">
          <div className="flex flex-wrap items-baseline justify-between gap-2">
            <div>
              <p className="label-caps">Open drawer</p>
              <p className="mt-1 text-2xl font-semibold text-gray-900">
                Expected {fmt(drawer.expectedCashEtb)} ETB
              </p>
            </div>
            {drawer.openedByName && (
              <p className="text-sm text-gray-500">Opened by {drawer.openedByName}</p>
            )}
          </div>
          <dl className="mt-4 grid gap-3 sm:grid-cols-5 text-sm">
            <div>
              <dt className="text-gray-500">Opening</dt>
              <dd className="font-medium">{fmt(drawer.openingBalanceEtb)}</dd>
            </div>
            <div>
              <dt className="text-gray-500">Sales</dt>
              <dd className="font-medium">{fmt(drawer.cashSalesEtb)}</dd>
            </div>
            <div>
              <dt className="text-gray-500">Cash in</dt>
              <dd className="font-medium">{fmt(drawer.cashInEtb)}</dd>
            </div>
            <div>
              <dt className="text-gray-500">Cash out</dt>
              <dd className="font-medium">{fmt(drawer.cashOutEtb)}</dd>
            </div>
            <div>
              <dt className="text-gray-500">Refunds</dt>
              <dd className="font-medium">{fmt(drawer.cashRefundsEtb)}</dd>
            </div>
          </dl>
        </div>
      ) : (
        <div className="card mb-6 text-sm text-gray-500">
          No open drawer. Open the till with an opening balance before cash sales and reconciliation.
        </div>
      )}

      {products.length === 0 ? (
        <EmptyState
          icon={ShoppingCart}
          title="No retail products in stock"
          description="You can still charge a service amount. Add PRODUCT inventory items to sell retail at checkout."
        />
      ) : (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {products.map((p) => (
            <div key={p.id} className="card !p-4">
              <p className="font-semibold text-gray-900">{p.name}</p>
              <p className="mt-1 text-sm text-gray-500">
                Stock {p.quantity} · {(p.priceEtb ?? 0).toLocaleString()} ETB
              </p>
            </div>
          ))}
        </div>
      )}

      <Modal open={drawerOpen} onClose={() => setDrawerOpen(false)} title="Open cash drawer">
        <div className="space-y-4">
          <FormField label="Opening balance (ETB)">
            <Input value={openingBalance} onChange={(e) => setOpeningBalance(e.target.value)} inputMode="decimal" />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={openDrawer}>
            Open drawer
          </button>
        </div>
      </Modal>

      <Modal
        open={movementOpen !== null}
        onClose={() => setMovementOpen(null)}
        title={movementOpen === 'in' ? 'Cash in' : 'Cash out'}
      >
        <div className="space-y-4">
          <FormField label="Amount (ETB)">
            <Input value={movementAmount} onChange={(e) => setMovementAmount(e.target.value)} inputMode="decimal" />
          </FormField>
          <FormField label="Reason">
            <Input value={movementReason} onChange={(e) => setMovementReason(e.target.value)} />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={submitMovement}>
            Record
          </button>
        </div>
      </Modal>

      <Modal open={closeOpen} onClose={() => setCloseOpen(false)} title="Close cash drawer">
        <div className="space-y-4">
          {drawer && (
            <p className="text-sm text-gray-600">
              Expected: <strong>{fmt(drawer.expectedCashEtb)} ETB</strong>
              <span className="mt-1 block text-xs text-gray-500">
                Opening {fmt(drawer.openingBalanceEtb)} + sales {fmt(drawer.cashSalesEtb)} + in{' '}
                {fmt(drawer.cashInEtb)} − out {fmt(drawer.cashOutEtb)} − refunds{' '}
                {fmt(drawer.cashRefundsEtb)}
              </span>
            </p>
          )}
          <FormField label="Physical cash count (ETB)">
            <Input value={actualCount} onChange={(e) => setActualCount(e.target.value)} inputMode="decimal" />
          </FormField>
          <FormField label="Notes (optional)">
            <Input value={closeNotes} onChange={(e) => setCloseNotes(e.target.value)} />
          </FormField>
          <button type="button" className="btn-primary w-full" disabled={busy} onClick={closeDrawer}>
            Close &amp; record variance
          </button>
        </div>
      </Modal>

      <Modal open={saleOpen} onClose={() => setSaleOpen(false)} title="Walk-in POS checkout" size="lg">
        <div className="space-y-4">
          <FormField label="Customer">
            <Select
              value={customerId}
              onChange={setCustomerId}
              options={customers.map((c) => ({ value: c.id, label: c.fullName }))}
              placeholder="Select customer"
            />
          </FormField>
          <FormField label="Barber">
            <Select
              value={barberId}
              onChange={setBarberId}
              options={barbers.map((b) => ({ value: b.id, label: b.fullName }))}
              placeholder="Select barber"
            />
          </FormField>
          <FormField label="Service amount (ETB)">
            <Input value={serviceAmount} onChange={(e) => setServiceAmount(e.target.value)} inputMode="decimal" />
          </FormField>

          {products.length > 0 && (
            <div className="space-y-2">
              <p className="label-caps">Products</p>
              <div className="max-h-48 space-y-2 overflow-y-auto rounded-2xl border border-gray-200 p-2">
                {products.slice(0, 12).map((p) => {
                  const qty = selectedProducts[p.id] ?? 0;
                  return (
                    <div key={p.id} className="flex items-center justify-between gap-2 px-1 py-1">
                      <div>
                        <p className="text-sm font-medium text-gray-900">
                          {p.name} ({(p.priceEtb ?? 0).toLocaleString()} ETB)
                        </p>
                        <p className="text-xs text-gray-500">Stock {p.quantity}</p>
                      </div>
                      <div className="flex items-center gap-2">
                        <button
                          type="button"
                          className="rounded-lg border border-gray-200 px-2 py-1 text-sm"
                          disabled={qty <= 0}
                          onClick={() => setQty(p.id, qty - 1, p.quantity)}
                        >
                          −
                        </button>
                        <span className="w-6 text-center text-sm">{qty}</span>
                        <button
                          type="button"
                          className="rounded-lg border border-gray-200 px-2 py-1 text-sm"
                          disabled={qty >= p.quantity}
                          onClick={() => setQty(p.id, qty + 1, p.quantity)}
                        >
                          +
                        </button>
                      </div>
                    </div>
                  );
                })}
              </div>
              <p className="text-sm font-medium text-brand-dark">
                Products subtotal: {productTotal.toLocaleString()} ETB
              </p>
            </div>
          )}

          <FormField label="Payment method">
            <Select
              value={paymentMethod}
              onChange={setPaymentMethod}
              options={[
                { value: 'CASH', label: 'Cash' },
                { value: 'TELEBIRR', label: 'Telebirr' },
                { value: 'CBE_BIRR', label: 'CBE Birr' },
              ]}
            />
          </FormField>

          <button type="button" className="btn-primary w-full" disabled={busy} onClick={submitSale}>
            Charge{' '}
            {(
              (Number(serviceAmount) || 0) + productTotal
            ).toLocaleString()}{' '}
            ETB
          </button>
        </div>
      </Modal>
    </div>
  );
}
