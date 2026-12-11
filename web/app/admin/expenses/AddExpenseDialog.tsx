'use client';

import { useEffect, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input, Textarea } from '@/components/ui/Input';
import { ChipGroup } from '@/components/ui/Segmented';
import { useToast } from '@/components/ui/Toast';
import { addExpense } from '@/lib/db/expenses';
import { useT } from '@/lib/i18n/context';
import { todayStr } from '@/lib/format';
import { EXPENSE_KINDS, expenseKindLabel, type ExpenseKind } from '@/lib/shopTypes';

export function AddExpenseDialog({ open, onClose, onSaved }: { open: boolean; onClose: () => void; onSaved: () => void }) {
  const t = useT();
  const toast = useToast();
  const [kind, setKind] = useState<ExpenseKind>('vendor');
  const [amount, setAmount] = useState('');
  const [payee, setPayee] = useState('');
  const [period, setPeriod] = useState('');
  const [billNo, setBillNo] = useState('');
  const [note, setNote] = useState('');
  const [spentOn, setSpentOn] = useState(todayStr());
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setKind('vendor');
    setAmount('');
    setPayee('');
    setPeriod('');
    setBillNo('');
    setNote('');
    setSpentOn(todayStr());
    setBusy(false);
    setErr(null);
  }, [open]);

  const isSalary = kind === 'salary';
  const isVendor = kind === 'vendor';

  const save = async () => {
    setErr(null);
    const amt = parseFloat(amount);
    if (!(amt > 0)) return setErr(t('Enter an amount'));
    setBusy(true);
    try {
      await addExpense({
        kind,
        amount: amt,
        payee,
        workerId: null,
        period,
        note,
        billNo,
        spentOn,
      });
      toast.show(t('Expense added'));
      onSaved();
    } catch (e: any) {
      setBusy(false);
      toast.show(e?.message ?? `${e}`, { error: true });
    }
  };

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={t('Add an expense')}
      size="md"
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onClose} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button onClick={save} busy={busy}>
            {t('Save')}
          </Button>
        </div>
      }
    >
      <div className="space-y-4">
        <div>
          <span className="mb-1.5 block text-[13px] font-semibold text-ink-2">{t('Type')}</span>
          <ChipGroup
            selected={[kind]}
            onToggle={(v) => setKind(v as ExpenseKind)}
            options={EXPENSE_KINDS.map((k) => ({ value: k, label: t(expenseKindLabel[k]) }))}
          />
        </div>

        <div className="grid gap-4 sm:grid-cols-2">
          <Input label={t('Amount (₹)')} inputMode="decimal" value={amount} onChange={(e) => setAmount(e.target.value.replace(/[^\d.]/g, ''))} autoFocus />
          <Input label={t('Spent on')} type="date" value={spentOn} onChange={(e) => setSpentOn(e.target.value)} />
          <Input label={isSalary ? t('Manager name') : t('Payee')} value={payee} onChange={(e) => setPayee(e.target.value)} />
          {isSalary && <Input label={t('Month')} placeholder={t('e.g. Nov 2026')} value={period} onChange={(e) => setPeriod(e.target.value)} />}
          {isVendor && <Input label={t('Bill no.')} value={billNo} onChange={(e) => setBillNo(e.target.value)} />}
        </div>

        <Textarea label={t('Note')} value={note} onChange={(e) => setNote(e.target.value)} className="min-h-[70px]" />

        {err && <p className="text-sm font-medium text-danger">{err}</p>}
      </div>
    </Dialog>
  );
}
