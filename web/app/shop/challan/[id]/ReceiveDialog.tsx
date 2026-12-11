'use client';

import { useEffect, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input, Textarea } from '@/components/ui/Input';
import { useToast } from '@/components/ui/Toast';
import { receiveChallan } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { todayStr } from '@/lib/format';
import { SIZE_LABELS, type RawChallan, type RawChallanLine } from '@/lib/shopTypes';

export function ReceiveDialog({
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
  const [recvDate, setRecvDate] = useState(todayStr());
  const [note, setNote] = useState('');
  // lineId -> [M, L, XL, XXL] as strings
  const [vals, setVals] = useState<Record<string, string[]>>({});
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!open) return;
    setRecvDate(todayStr());
    setNote('');
    const init: Record<string, string[]> = {};
    for (const l of lines) init[l.id] = (l.recvSizes ?? l.sizes).map((n) => String(n));
    setVals(init);
    setBusy(false);
  }, [open, lines]);

  const fillComplete = () => {
    const next: Record<string, string[]> = {};
    for (const l of lines) next[l.id] = l.sizes.map((n) => String(n));
    setVals(next);
  };

  const setCell = (lineId: string, i: number, raw: string) => {
    const v = raw.replace(/\D/g, '');
    setVals((s) => {
      const arr = [...(s[lineId] ?? ['0', '0', '0', '0'])];
      arr[i] = v;
      return { ...s, [lineId]: arr };
    });
  };

  const save = async () => {
    setBusy(true);
    try {
      const recv = lines.map((l) => ({
        lineId: l.id,
        recvSizes: (vals[l.id] ?? []).map((s) => Number(s) || 0).slice(0, 4),
      }));
      await receiveChallan(challan.id, recv, recvDate, note, challan.factoryLotNo != null);
      toast.show(t('Goods received'));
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
      title={t('Receive goods')}
      size="lg"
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
        <div className="flex flex-wrap items-end gap-3">
          <div className="w-48">
            <Input label={t('Received date')} type="date" value={recvDate} onChange={(e) => setRecvDate(e.target.value)} />
          </div>
          <Button type="button" variant="outline" onClick={fillComplete} className="h-11">
            {t('Fill complete')}
          </Button>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="text-left text-xs text-muted">
                <th className="py-1 pr-2">{t('Colour')}</th>
                {SIZE_LABELS.map((s) => (
                  <th key={s} className="px-1 text-center">{s}</th>
                ))}
                <th className="pl-1 text-right">{t('Sent')}</th>
              </tr>
            </thead>
            <tbody>
              {lines.map((l) => (
                <tr key={l.id} className="border-t border-line">
                  <td className="py-1.5 pr-2 font-semibold text-ink">
                    {l.colour}
                    <span className="ml-1 text-xs text-muted">{l.cat === 'top' ? t('Top') : t('Bottom')}</span>
                  </td>
                  {[0, 1, 2, 3].map((i) => (
                    <td key={i} className="px-1">
                      <input
                        inputMode="numeric"
                        value={vals[l.id]?.[i] ?? ''}
                        onChange={(e) => setCell(l.id, i, e.target.value)}
                        className="w-14 rounded-md border border-line bg-surface-2 px-2 py-1.5 text-center text-ink outline-none focus:border-primary focus:ring-2 focus:ring-primary/20"
                      />
                    </td>
                  ))}
                  <td className="pl-1 text-right text-muted">{l.pieces}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        <Textarea label={t('Receive note')} value={note} onChange={(e) => setNote(e.target.value)} className="min-h-[70px]" />
      </div>
    </Dialog>
  );
}
