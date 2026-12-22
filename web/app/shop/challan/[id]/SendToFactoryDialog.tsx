'use client';

import { useEffect, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Select } from '@/components/ui/Select';
import { useToast } from '@/components/ui/Toast';
import { sendToFactory } from '@/lib/db/shop';
import { useWorkers, usePatterns } from '@/lib/hooks/data';
import { useT } from '@/lib/i18n/context';
import type { RawChallan, RawChallanLine } from '@/lib/shopTypes';

/** Admin sends a saved Factory challan into production: picks the cutting master
 *  and the Top / Pant patterns, which creates the lot. */
export function SendToFactoryDialog({
  open,
  onClose,
  challan,
  lines,
  onSaved,
}: {
  open: boolean;
  onClose: () => void;
  challan: RawChallan;
  lines: RawChallanLine[];
  onSaved: () => void;
}) {
  const t = useT();
  const toast = useToast();
  const { data: workers } = useWorkers();
  const { data: patterns } = usePatterns();
  const masters = workers.filter((w) => w.isActive && w.types.includes('cut'));
  const [masterId, setMasterId] = useState('');
  const [topPattern, setTopPattern] = useState('');
  const [pantPattern, setPantPattern] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setMasterId('');
    setTopPattern('');
    setPantPattern('');
    setBusy(false);
    setErr(null);
  }, [open]);

  const patternOptions = [{ value: '', label: t('None') }, ...patterns.map((p) => ({ value: p.id, label: p.name }))];

  const send = async () => {
    setErr(null);
    if (!masterId) return setErr(t('Select the cutting master.'));
    if (lines.some((l) => l.cat !== 'bottom') && !topPattern) return setErr(t('Select a Top pattern (tops have quantities).'));
    if (lines.some((l) => l.cat === 'bottom') && !pantPattern) return setErr(t('Select a Pant pattern (pants have quantities).'));
    setBusy(true);
    try {
      await sendToFactory(challan.id, masterId, topPattern || null, pantPattern || null);
      toast.show(t('Sent to factory — lot created'));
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
      title={t('Send to factory')}
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onClose} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button onClick={send} busy={busy}>
            {t('Send to factory')}
          </Button>
        </div>
      }
    >
      <div className="space-y-3">
        <Select
          label={t('Cutting master')}
          value={masterId}
          onChange={(e) => setMasterId(e.target.value)}
          placeholder={t('Select name')}
          options={masters.map((w) => ({ value: w.id, label: w.fullName }))}
        />
        <Select label={t('Top pattern')} value={topPattern} onChange={(e) => setTopPattern(e.target.value)} options={patternOptions} />
        <Select label={t('Pant pattern')} value={pantPattern} onChange={(e) => setPantPattern(e.target.value)} options={patternOptions} />
        {err && <p className="text-sm font-medium text-danger">{err}</p>}
      </div>
    </Dialog>
  );
}
