'use client';

import { useEffect, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { useToast } from '@/components/ui/Toast';
import { useT } from '@/lib/i18n/context';
import { upsertPattern } from '@/lib/db/patterns';
import { newUuid } from '@/lib/db/storage';
import { workshopId } from '@/lib/db/workshop';
import type { RatePattern } from '@/lib/types';

export const DEPTS: [string, string][] = [
  ['cut', 'Cutting'],
  ['stitch', 'Stitching'],
  ['trim', 'Thread trimming'],
  ['iron', 'Ironing & packing'],
];
export const GARMENTS: [string, string][] = [
  ['top', 'Tops'],
  ['pant', 'Pants'],
];

const fmt = (n: number) => (Number.isInteger(n) ? String(n) : String(n));

/** Mirrors pattern_form_screen.dart. `pattern` null = create. */
export function PatternDialog({
  open,
  onClose,
  pattern,
  all,
}: {
  open: boolean;
  onClose: () => void;
  pattern: RatePattern | null;
  all: RatePattern[];
}) {
  const t = useT();
  const toast = useToast();
  const [name, setName] = useState('');
  const [rates, setRates] = useState<Record<string, string>>({});
  const [nameErr, setNameErr] = useState<string | null>(null);
  const [rateErr, setRateErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!open) return;
    setName(pattern?.name ?? '');
    const r: Record<string, string> = {};
    if (pattern) for (const [k, v] of Object.entries(pattern.rates)) if (v > 0) r[k] = fmt(v);
    setRates(r);
    setNameErr(null);
    setRateErr(null);
    setBusy(false);
  }, [open, pattern]);

  const setRate = (key: string, raw: string) => {
    if (!/^\d*\.?\d{0,2}$/.test(raw)) return;
    setRates((s) => ({ ...s, [key]: raw }));
  };

  async function save() {
    if (busy) return;
    const n = name.trim();
    let nErr: string | null = null;
    if (!n) nErr = t('Enter a name');
    else if (all.some((p) => p.id !== pattern?.id && p.name.trim().toLowerCase() === n.toLowerCase()))
      nErr = t('A pattern with this name already exists');
    const out: Record<string, number> = {};
    for (const [k, v] of Object.entries(rates)) {
      const num = parseFloat(v);
      if (num > 0) out[k] = num;
    }
    const rErr = Object.keys(out).length === 0 ? t('Enter at least one rate above 0') : null;
    setNameErr(nErr);
    setRateErr(rErr);
    if (nErr || rErr) return;

    setBusy(true);
    try {
      await upsertPattern({
        id: pattern?.id ?? newUuid(),
        workshopId: pattern?.workshopId ?? (await workshopId()),
        name: n,
        rates: out,
      });
      toast.show(pattern ? t('Pattern updated') : t('Pattern created'));
      onClose();
    } catch (e: any) {
      setBusy(false);
      toast.show(`${t('Could not save')}: ${e?.message ?? e}`, { error: true });
    }
  }

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={pattern ? t('Edit pattern') : t('Create a pattern')}
      size="md"
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onClose} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button onClick={save} busy={busy}>
            {t('Save pattern')}
          </Button>
        </div>
      }
    >
      <form
        onSubmit={(e) => {
          e.preventDefault();
          save();
        }}
        className="space-y-5"
      >
        <Input
          label={t('Pattern name')}
          placeholder={t('e.g. Standard kurta set')}
          value={name}
          onChange={(e) => {
            setName(e.target.value);
            setNameErr(null);
          }}
          error={nameErr}
          autoFocus
        />

        <div>
          <h4 className="mb-2 font-head text-base font-bold text-ink">{t('Rate per piece (₹)')}</h4>
          <div className="grid grid-cols-[1fr_5.5rem_5.5rem] items-center gap-x-2 gap-y-3 sm:grid-cols-[1fr_7rem_7rem]">
            <span />
            {GARMENTS.map(([g, label]) => (
              <span key={g} className="text-center text-sm font-bold text-ink">
                {t(label)}
              </span>
            ))}
            {DEPTS.map(([d, dLabel]) => (
              <Row key={d} label={t(dLabel)}>
                {GARMENTS.map(([g, gLabel]) => (
                  <input
                    key={g}
                    inputMode="decimal"
                    placeholder="0"
                    aria-label={`${t(dLabel)} — ${t(gLabel)}`}
                    value={rates[`${d}_${g}`] ?? ''}
                    onChange={(e) => {
                      setRate(`${d}_${g}`, e.target.value);
                      setRateErr(null);
                    }}
                    className="w-full rounded-md border border-transparent bg-field px-2 py-2.5 text-center text-ink outline-none transition placeholder:text-muted focus:border-primary focus:ring-2 focus:ring-primary/30"
                  />
                ))}
              </Row>
            ))}
          </div>
          {rateErr && <p className="mt-3 text-sm font-medium text-danger">{rateErr}</p>}
          <p className="mt-3 text-sm text-muted">
            {t('Leave a rate blank or 0 if that work is not paid for this garment.')}
          </p>
        </div>
      </form>
    </Dialog>
  );
}

function Row({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <>
      <span className="text-sm text-ink">{label}</span>
      {children}
    </>
  );
}
