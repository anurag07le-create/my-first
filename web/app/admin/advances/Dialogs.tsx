'use client';

import { useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { useToast } from '@/components/ui/Toast';
import { useT } from '@/lib/i18n/context';
import { money } from '@/lib/format';
import { giveAdvance, repayAdvance } from '@/lib/db/advances';
import type { Worker } from '@/lib/types';

function Footer({
  onClose,
  onOk,
  okLabel,
  busy,
}: {
  onClose: () => void;
  onOk: () => void;
  okLabel: string;
  busy: boolean;
}) {
  const t = useT();
  return (
    <div className="flex justify-end gap-2">
      <Button variant="outline" size="sm" onClick={onClose} disabled={busy}>
        {t('Cancel')}
      </Button>
      <Button size="sm" busy={busy} onClick={onOk}>
        {okLabel}
      </Button>
    </div>
  );
}

export function GiveDialog({
  open,
  onClose,
  workers,
  preset,
}: {
  open: boolean;
  onClose: () => void;
  workers: Worker[];
  preset: Worker | null;
}) {
  const t = useT();
  const toast = useToast();
  const [workerId, setWorkerId] = useState(preset?.id ?? workers[0]?.id ?? '');
  const [amount, setAmount] = useState('');
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false);

  async function submit() {
    const w = preset ?? workers.find((x) => x.id === workerId);
    if (!w) return;
    const amt = parseFloat(amount.trim()) || 0;
    if (amt <= 0) {
      toast.show(t('Enter a valid amount.'), { error: true });
      return;
    }
    setBusy(true);
    try {
      await giveAdvance(w.id, amt, note.trim() || null);
      toast.show(`Advance of ${money(amt)} given to ${w.fullName}`);
      onClose();
    } catch (e: any) {
      toast.show(String(e?.message ?? e), { error: true });
    } finally {
      setBusy(false);
    }
  }

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={t('Give advance')}
      footer={<Footer onClose={onClose} onOk={submit} okLabel={t('Give')} busy={busy} />}
    >
      <div className="space-y-3">
        {preset ? (
          <div className="font-bold text-ink">{preset.fullName}</div>
        ) : (
          <Select
            label={t('Worker')}
            value={workerId}
            onChange={(e) => setWorkerId(e.target.value)}
            options={workers.map((w) => ({ value: w.id, label: w.fullName }))}
          />
        )}
        <Input
          label={`${t('Amount')} (₹)`}
          type="number"
          inputMode="decimal"
          min={0}
          autoFocus
          value={amount}
          onChange={(e) => setAmount(e.target.value)}
        />
        <Input label={t('Note (optional)')} value={note} onChange={(e) => setNote(e.target.value)} />
      </div>
    </Dialog>
  );
}

export function RepayDialog({
  open,
  onClose,
  worker,
  balance,
}: {
  open: boolean;
  onClose: () => void;
  worker: Worker;
  balance: number;
}) {
  const t = useT();
  const toast = useToast();
  const [amount, setAmount] = useState(String(balance));
  const [busy, setBusy] = useState(false);

  async function submit() {
    const amt = parseFloat(amount.trim()) || 0;
    if (amt <= 0) {
      toast.show(t('Enter a valid amount.'), { error: true });
      return;
    }
    setBusy(true);
    try {
      await repayAdvance(worker.id, amt, null);
      toast.show(`Recorded ${money(amt)} repayment`);
      onClose();
    } catch (e: any) {
      toast.show(String(e?.message ?? e), { error: true });
    } finally {
      setBusy(false);
    }
  }

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={`Repayment from ${worker.fullName}`}
      footer={<Footer onClose={onClose} onOk={submit} okLabel={t('Record')} busy={busy} />}
    >
      <div className="space-y-3">
        <div className="text-ink">
          {t('Outstanding')}: {money(balance)}
        </div>
        <Input
          label={`${t('Amount repaid')} (₹)`}
          type="number"
          inputMode="decimal"
          min={0}
          autoFocus
          value={amount}
          onChange={(e) => setAmount(e.target.value)}
        />
      </div>
    </Dialog>
  );
}
