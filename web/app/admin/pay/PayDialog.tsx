'use client';

import { useMemo, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { ChipGroup, Segmented } from '@/components/ui/Segmented';
import { useToast } from '@/components/ui/Toast';
import { useT } from '@/lib/i18n/context';
import { money } from '@/lib/format';
import { markPaid } from '@/lib/db/payments';
import { repayAdvance } from '@/lib/db/advances';
import { payItemDue, type PayItem, type PayMode } from '@/lib/types';

type Adj = 'none' | 'half' | 'full' | 'custom';

/** Mirrors pay_screen.dart `_payAll`: pay every due item for one worker. */
export function PayDialog({
  open,
  onClose,
  name,
  unpaid,
  balance,
  onDone,
}: {
  open: boolean;
  onClose: () => void;
  name: string;
  unpaid: PayItem[];
  balance: number;
  onDone: () => void;
}) {
  const t = useT();
  const toast = useToast();
  const [mode, setMode] = useState<PayMode>('cash');
  const [adj, setAdj] = useState<Adj>('none');
  const [custom, setCustom] = useState('');
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false);

  const total = useMemo(() => unpaid.reduce((a, i) => a + payItemDue(i), 0), [unpaid]);
  // cap = advance balance limited to the total being paid (0 if no advance)
  const cap = balance > 0 ? Math.min(balance, total) : 0;
  const customNum = parseFloat(custom.trim()) || 0;
  const deduct =
    adj === 'half'
      ? Math.round(cap / 2)
      : adj === 'full'
        ? cap
        : adj === 'custom'
          ? customNum < 0
            ? 0
            : customNum > cap
              ? cap
              : customNum
          : 0;

  async function confirm() {
    if (!unpaid.length) return;
    setBusy(true);
    let paid = false;
    try {
      await markPaid(unpaid, { mode, note: note.trim() || null });
      paid = true; // payment rows are written — never let a retry double-pay
      if (deduct > 0) await repayAdvance(unpaid[0].workerId, deduct, 'Adjusted from pay');
      toast.show(
        `Paid ${money(total)} to ${name}${deduct > 0 ? `, ${money(deduct)} kept against advance` : ''}`,
      );
      onDone();
      onClose();
    } catch (e: any) {
      if (paid) {
        // Payment recorded; only the advance adjustment failed. Close + refresh so
        // the stale selection can't be re-submitted and pay twice.
        toast.show(`Paid ${money(total)} to ${name}, but the advance adjustment failed: ${e?.message ?? e}`, { error: true });
        onDone();
        onClose();
      } else {
        toast.show(`${t('Payment failed')}: ${e?.message ?? e}`, { error: true });
      }
    } finally {
      setBusy(false);
    }
  }

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={`Pay ${money(total)} to ${name}`}
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" size="sm" onClick={onClose} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button size="sm" busy={busy} onClick={confirm}>
            {t('Confirm')}
          </Button>
        </div>
      }
    >
      <div className="space-y-4">
        <div>
          <div className="mb-1.5 text-sm font-semibold text-ink">{t('Payment mode')}</div>
          <Segmented
            value={mode}
            onChange={(v) => setMode(v as PayMode)}
            options={[
              { value: 'cash', label: t('Cash') },
              { value: 'upi', label: t('UPI') },
            ]}
          />
        </div>

        <Input label={t('Note (optional)')} value={note} onChange={(e) => setNote(e.target.value)} />

        {cap > 0 && (
          <div className="rounded-lg border border-line bg-surface-2 p-3.5">
            <div className="font-head font-bold text-ink">{t('Adjust advance')}</div>
            <div className="mt-0.5 text-sm text-muted">Outstanding advance: {money(balance)}</div>
            <ChipGroup
              className="mt-3"
              selected={[adj]}
              onToggle={(v) => setAdj(v as Adj)}
              options={[
                { value: 'none', label: t('None') },
                { value: 'half', label: t('Half') },
                { value: 'full', label: t('Full') },
                { value: 'custom', label: t('Custom') },
              ]}
            />
            {adj === 'custom' && (
              <div className="mt-3">
                <Input
                  type="number"
                  inputMode="decimal"
                  min={0}
                  label={`Amount to deduct (max ${money(cap)})`}
                  value={custom}
                  onChange={(e) => setCustom(e.target.value)}
                />
              </div>
            )}
            <div className="mt-3 text-sm font-semibold text-ink">
              Pays {money(total - deduct)} cash, {money(deduct)} to advance.
            </div>
          </div>
        )}
      </div>
    </Dialog>
  );
}
