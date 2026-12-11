'use client';

import { useEffect, useMemo, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Segmented } from '@/components/ui/Segmented';
import { Select } from '@/components/ui/Select';
import { useToast } from '@/components/ui/Toast';
import { useFabricTypes, useRawInward, useRawJobbers, useRawLots, useUsedByLot } from '@/lib/hooks/data';
import { addRawJobber, createChallan, type ChallanLineDraft } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { todayStr, numStr } from '@/lib/format';
import {
  cutFor,
  DEFAULT_PER_PIECE,
  SIZE_LABELS,
  round2,
  type FabricCat,
  type JobType,
  type RawLot,
} from '@/lib/shopTypes';

interface PreviewLine extends ChallanLineDraft {
  balance: number;
}

export function NewChallanDialog({ open, onClose, onSaved }: { open: boolean; onClose: () => void; onSaved: () => void }) {
  const t = useT();
  const toast = useToast();
  const { data: inwards } = useRawInward();
  const { data: lots } = useRawLots();
  const { data: fabrics } = useFabricTypes();
  const { data: jobbers } = useRawJobbers();
  const used = useUsedByLot();

  const [jobType, setJobType] = useState<JobType>('outside');
  const [chDate, setChDate] = useState(todayStr());
  const [designNo, setDesignNo] = useState('');
  const [challanNo, setChallanNo] = useState('');
  const [returnDate, setReturnDate] = useState('');
  const [cuttingType, setCuttingType] = useState('Shop cutting');
  const [jobberId, setJobberId] = useState('');
  const [addingJobber, setAddingJobber] = useState(false);
  const [newJobber, setNewJobber] = useState('');
  const [jobBusy, setJobBusy] = useState(false);
  const [lengthInch, setLengthInch] = useState('');
  const [astar, setAstar] = useState('');
  const [topInwardId, setTopInwardId] = useState('');
  const [bottomInwardId, setBottomInwardId] = useState('');
  const [topPer, setTopPer] = useState(String(DEFAULT_PER_PIECE.top));
  const [bottomPer, setBottomPer] = useState(String(DEFAULT_PER_PIECE.bottom));
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setJobType('outside');
    setChDate(todayStr());
    setDesignNo('');
    setChallanNo('');
    setReturnDate('');
    setCuttingType('Shop cutting');
    setJobberId('');
    setAddingJobber(false);
    setNewJobber('');
    setLengthInch('');
    setAstar('');
    setTopInwardId('');
    setBottomInwardId('');
    setTopPer(String(DEFAULT_PER_PIECE.top));
    setBottomPer(String(DEFAULT_PER_PIECE.bottom));
    setBusy(false);
    setErr(null);
  }, [open]);

  const fabMap = useMemo(() => Object.fromEntries(fabrics.map((f) => [f.id, f])), [fabrics]);
  const lotsByInward = useMemo(() => {
    const m: Record<string, RawLot[]> = {};
    for (const l of lots) (m[l.inwardId] ??= []).push(l);
    return m;
  }, [lots]);

  const balance = (l: RawLot) => round2(l.metres - (used[l.id] ?? 0));

  // Inward options per category that still have cloth in hand.
  const optionsFor = (cat: FabricCat) =>
    inwards
      .filter((i) => i.fabricTypeId && fabMap[i.fabricTypeId]?.cat === cat)
      .map((i) => {
        const inwLots = (lotsByInward[i.id] ?? []).filter((l) => balance(l) > 0.0001);
        const rem = round2(inwLots.reduce((a, l) => a + balance(l), 0));
        return { inw: i, inwLots, rem };
      })
      .filter((o) => o.inwLots.length > 0)
      .map((o) => {
        const fab = o.inw.fabricTypeId ? fabMap[o.inw.fabricTypeId] : null;
        return {
          value: o.inw.id,
          label: `${fab?.name ?? ''} · ${o.inw.party} · ${numStr(o.rem)} m`,
        };
      });

  const topOptions = useMemo(() => optionsFor('top'), [inwards, lotsByInward, fabMap, used]); // eslint-disable-line
  const botOptions = useMemo(() => optionsFor('bottom'), [inwards, lotsByInward, fabMap, used]); // eslint-disable-line

  const buildLines = (inwardId: string, cat: FabricCat, perStr: string): PreviewLine[] => {
    const per = parseFloat(perStr);
    if (!inwardId || !(per > 0)) return [];
    const inwLots = (lotsByInward[inwardId] ?? []).filter((l) => balance(l) > 0.0001);
    const out: PreviewLine[] = [];
    for (const lot of inwLots) {
      const bal = balance(lot);
      const c = cutFor(bal, per);
      if (c.total >= 1) {
        out.push({
          rawLotId: lot.id,
          colour: lot.colour,
          cat,
          metresUsed: c.used,
          metresPerPiece: per,
          sizes: c.sizes,
          pieces: c.total,
          leftM: c.left,
          balance: bal,
        });
      }
    }
    return out;
  };

  const topLines = useMemo(() => buildLines(topInwardId, 'top', topPer), [topInwardId, topPer, lotsByInward, used]); // eslint-disable-line
  const botLines = useMemo(() => buildLines(bottomInwardId, 'bottom', bottomPer), [bottomInwardId, bottomPer, lotsByInward, used]); // eslint-disable-line

  const totalPcs = [...topLines, ...botLines].reduce((a, l) => a + l.pieces, 0);

  const addJobber = async () => {
    const n = newJobber.trim();
    if (!n) return;
    setJobBusy(true);
    try {
      await addRawJobber(n, '', '');
      const match = jobbers.find((j) => j.name.toLowerCase() === n.toLowerCase());
      if (match) setJobberId(match.id);
      setNewJobber('');
      setAddingJobber(false);
      toast.show(t('Cutting master added'));
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setJobBusy(false);
    }
  };

  const setPer = (set: (s: string) => void) => (raw: string) => {
    if (/^\d*\.?\d{0,2}$/.test(raw)) set(raw);
  };

  const save = async () => {
    setErr(null);
    if (!challanNo.trim()) return setErr(t('Enter the challan no.'));
    if (!designNo.trim()) return setErr(t('Enter the design no.'));
    if (jobType === 'outside' && !jobberId) return setErr(t('Pick a cutting master'));
    const lines = [...topLines, ...botLines].map(({ balance: _b, ...l }) => l);
    if (lines.length === 0) return setErr(t('Pick cloth that yields at least one piece'));

    setBusy(true);
    try {
      await createChallan({
        jobType,
        chDate,
        designNo,
        challanNo,
        returnDate: returnDate || null,
        cuttingType,
        jobberId: jobType === 'outside' ? jobberId : null,
        lengthInch: lengthInch ? parseFloat(lengthInch) : null,
        astar,
        topCut: topLines.length ? parseFloat(topPer) : null,
        bottomCut: botLines.length ? parseFloat(bottomPer) : null,
        lines,
      });
      toast.show(t('Challan created'));
      onSaved();
    } catch (e: any) {
      setBusy(false);
      if (e?.code === '23505') toast.show(t('A challan with this number already exists.'), { error: true });
      else toast.show(e?.message ?? `${e}`, { error: true });
    }
  };

  const MaterialSection = ({
    title,
    options,
    value,
    onPick,
    per,
    onPer,
    lines,
  }: {
    title: string;
    options: { value: string; label: string }[];
    value: string;
    onPick: (v: string) => void;
    per: string;
    onPer: (v: string) => void;
    lines: PreviewLine[];
  }) => (
    <div className="rounded-lg border border-line p-3">
      <h4 className="mb-2 font-head text-sm font-bold text-ink">{title}</h4>
      {options.length === 0 ? (
        <p className="text-sm text-muted">{t('No cloth in hand for this.')}</p>
      ) : (
        <>
          <div className="flex items-end gap-2">
            <div className="flex-1">
              <Select value={value} onChange={(e) => onPick(e.target.value)} placeholder={t('None')} options={options} />
            </div>
            <div className="w-24">
              <Input label={t('Cut (m/pc)')} inputMode="decimal" value={per} onChange={(e) => onPer(e.target.value)} />
            </div>
          </div>
          {value && lines.length === 0 && <p className="mt-2 text-sm text-warning">{t('No full piece at this cut.')}</p>}
          {lines.length > 0 && (
            <div className="mt-2 overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-left text-xs text-muted">
                    <th className="py-1 pr-2">{t('Colour')}</th>
                    <th className="px-1">M/L/XL/XXL</th>
                    <th className="px-1 text-right">{t('Pcs')}</th>
                    <th className="px-1 text-right">{t('Used')}</th>
                    <th className="pl-1 text-right">{t('Left')}</th>
                  </tr>
                </thead>
                <tbody>
                  {lines.map((l) => (
                    <tr key={l.rawLotId} className="border-t border-line">
                      <td className="py-1 pr-2 font-semibold text-ink">{l.colour}</td>
                      <td className="px-1 text-ink-2">{l.sizes.join(' / ')}</td>
                      <td className="px-1 text-right font-bold text-primary">{l.pieces}</td>
                      <td className="px-1 text-right text-ink-2">{numStr(l.metresUsed)}</td>
                      <td className="pl-1 text-right text-ink-2">{numStr(l.leftM)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </>
      )}
    </div>
  );

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={t('New cutting challan')}
      size="xl"
      footer={
        <div className="flex items-center justify-between gap-2">
          <span className="text-sm text-muted">
            {t('Total pcs')}: <span className="font-bold text-ink">{totalPcs}</span>
          </span>
          <div className="flex gap-2">
            <Button variant="outline" onClick={onClose} disabled={busy}>
              {t('Cancel')}
            </Button>
            <Button onClick={save} busy={busy}>
              {t('Create challan')}
            </Button>
          </div>
        </div>
      }
    >
      <div className="space-y-4">
        <Segmented
          value={jobType}
          onChange={(v) => setJobType(v as JobType)}
          options={[
            { value: 'outside', label: t('Outside job') },
            { value: 'factory', label: t('Factory') },
          ]}
        />

        <div className="grid gap-4 sm:grid-cols-2">
          <Input label={t('Challan no.')} value={challanNo} onChange={(e) => setChallanNo(e.target.value)} />
          <Input label={t('Design no.')} value={designNo} onChange={(e) => setDesignNo(e.target.value)} />
          <Input label={t('Challan date')} type="date" value={chDate} onChange={(e) => setChDate(e.target.value)} />
          <Input label={t('Return date')} type="date" value={returnDate} onChange={(e) => setReturnDate(e.target.value)} />
          <Input label={t('Length (inch)')} inputMode="decimal" value={lengthInch} onChange={(e) => setLengthInch(e.target.value.replace(/[^\d.]/g, ''))} />
          <Input label={t('Astar')} value={astar} onChange={(e) => setAstar(e.target.value)} />
        </div>

        {jobType === 'outside' && (
          <div className="grid gap-4 sm:grid-cols-2">
            <Input label={t('Cutting type')} value={cuttingType} onChange={(e) => setCuttingType(e.target.value)} />
            <div>
              <div className="flex items-end gap-2">
                <div className="flex-1">
                  <Select
                    label={t('Cutting master')}
                    value={jobberId}
                    onChange={(e) => setJobberId(e.target.value)}
                    placeholder={t('Select')}
                    options={jobbers.map((j) => ({ value: j.id, label: j.name }))}
                  />
                </div>
                <Button type="button" variant="outline" className="h-11" onClick={() => setAddingJobber((v) => !v)}>
                  {t('New')}
                </Button>
              </div>
              {addingJobber && (
                <div className="mt-2 flex items-end gap-2">
                  <div className="flex-1">
                    <Input placeholder={t('New cutting master name')} value={newJobber} onChange={(e) => setNewJobber(e.target.value)} />
                  </div>
                  <Button type="button" className="h-11" busy={jobBusy} onClick={addJobber}>
                    {t('Add')}
                  </Button>
                </div>
              )}
            </div>
          </div>
        )}

        <MaterialSection title={t('Top material')} options={topOptions} value={topInwardId} onPick={setTopInwardId} per={topPer} onPer={setPer(setTopPer)} lines={topLines} />
        <MaterialSection title={t('Bottom material')} options={botOptions} value={bottomInwardId} onPick={setBottomInwardId} per={bottomPer} onPer={setPer(setBottomPer)} lines={botLines} />

        {err && <p className="text-sm font-medium text-danger">{err}</p>}
        <p className="text-xs text-muted">{SIZE_LABELS.join(' / ')} — {t('pieces are split as evenly as possible, earlier sizes first.')}</p>
      </div>
    </Dialog>
  );
}
