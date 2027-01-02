'use client';

import { useEffect, useMemo, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { PhotoField } from '@/components/PhotoField';
import { useToast } from '@/components/ui/Toast';
import { useFabricTypes, useRawInward, useRawLots, useUsedByLot } from '@/lib/hooks/data';
import { createChallan, listCutPatterns, type ChallanLineDraft } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { todayStr, numStr } from '@/lib/format';
import {
  cutFor,
  DEFAULT_PER_PIECE,
  SIZE_LABELS,
  round2,
  type CutPattern,
  type FabricCat,
  type RawLot,
} from '@/lib/shopTypes';

/** today + 21 days as yyyy-mm-dd (default return date). */
function returnDefault(): string {
  const d = new Date();
  d.setDate(d.getDate() + 21);
  return todayStr(d);
}

export function NewChallanDialog({ open, onClose, onSaved }: { open: boolean; onClose: () => void; onSaved: () => void }) {
  const t = useT();
  const toast = useToast();
  const { data: inwards } = useRawInward();
  const { data: lots } = useRawLots();
  const { data: fabrics } = useFabricTypes();
  const used = useUsedByLot();

  const [chDate, setChDate] = useState(todayStr());
  const [designNo, setDesignNo] = useState('');
  const [returnDate, setReturnDate] = useState(returnDefault());
  const [lengthInch, setLengthInch] = useState('');
  const [astar, setAstar] = useState('');
  const [topIds, setTopIds] = useState<string[]>([]); // selected top inwards (each its own block)
  const [botIds, setBotIds] = useState<string[]>([]);
  const [pers, setPers] = useState<Record<string, string>>({}); // `${cat}:${inwardId}` -> cut (m/pc)
  const [useM, setUseM] = useState<Record<string, string>>({}); // rawLotId -> "metres to use"
  const [challanPhoto, setChallanPhoto] = useState<Blob | null>(null);
  const [challanPhotoPreview, setChallanPhotoPreview] = useState<string | null>(null);
  const [patterns, setPatterns] = useState<CutPattern[]>([]);
  const [patternId, setPatternId] = useState('');
  const [patTop, setPatTop] = useState<number | null>(null);
  const [patBottom, setPatBottom] = useState<number | null>(null);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setChDate(todayStr());
    setDesignNo('');
    setReturnDate(returnDefault());
    setLengthInch('');
    setAstar('');
    setTopIds([]);
    setBotIds([]);
    setPers({});
    setUseM({});
    setChallanPhoto(null);
    setChallanPhotoPreview(null);
    setPatternId('');
    setPatTop(null);
    setPatBottom(null);
    listCutPatterns().then(setPatterns).catch(() => setPatterns([]));
    setBusy(false);
    setErr(null);
  }, [open]);

  const pickPattern = (id: string) => {
    setPatternId(id);
    const p = patterns.find((x) => x.id === id) ?? null;
    setPatTop(p?.topCut ?? null);
    setPatBottom(p?.bottomCut ?? null);
    setPers({}); // let the pattern default apply to the blocks
  };

  const fabMap = useMemo(() => Object.fromEntries(fabrics.map((f) => [f.id, f])), [fabrics]);
  const lotsByInward = useMemo(() => {
    const m: Record<string, RawLot[]> = {};
    for (const l of lots) (m[l.inwardId] ??= []).push(l);
    return m;
  }, [lots]);

  const balance = (l: RawLot) => round2(l.metres - (used[l.id] ?? 0));

  const useMetresFor = (lotId: string): number | null => {
    const v = parseFloat(useM[lotId] ?? '');
    return Number.isFinite(v) && v > 0 ? v : null;
  };
  const setUse = (lotId: string) => (raw: string) => {
    if (/^\d*\.?\d{0,2}$/.test(raw)) setUseM((s) => ({ ...s, [lotId]: raw }));
  };

  // Inward options per category that still have cloth in hand.
  const optionsFor = (cat: FabricCat) =>
    inwards
      .filter((i) => i.fabricTypeId && fabMap[i.fabricTypeId]?.cat === cat)
      .map((i) => {
        const inwLots = (lotsByInward[i.id] ?? []).filter((l) => balance(l) > 0.0001);
        const rem = round2(inwLots.reduce((a, l) => a + balance(l), 0));
        return { inw: i, inwLots, rem };
      })
      // Hide stock inwards with less than 4 m left (too little for a full size set).
      .filter((o) => o.inwLots.length > 0 && o.rem >= 4)
      .map((o) => {
        const fab = o.inw.fabricTypeId ? fabMap[o.inw.fabricTypeId] : null;
        return {
          value: o.inw.id,
          label: `${fab?.name ?? ''} · ${o.inw.party} · ${numStr(o.rem)} m`,
        };
      });

  const topOptions = useMemo(() => optionsFor('top'), [inwards, lotsByInward, fabMap, used]); // eslint-disable-line
  const botOptions = useMemo(() => optionsFor('bottom'), [inwards, lotsByInward, fabMap, used]); // eslint-disable-line

  const lotsOf = (inwardId: string): RawLot[] =>
    (lotsByInward[inwardId] ?? []).filter((l) => balance(l) > 0.0001);

  const buildLines = (inwardId: string, cat: FabricCat, perStr: string): ChallanLineDraft[] => {
    const per = parseFloat(perStr);
    if (!inwardId || !(per > 0)) return [];
    const out: ChallanLineDraft[] = [];
    for (const lot of lotsOf(inwardId)) {
      const c = cutFor(balance(lot), per, useMetresFor(lot.id));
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
        });
      }
    }
    return out;
  };

  // A picked cut pattern sets the default top/bottom cut (overridable per block).
  const defaultPerFor = (cat: FabricCat): string => {
    const v = cat === 'top' ? patTop : patBottom;
    return v != null ? String(v) : String(DEFAULT_PER_PIECE[cat]);
  };
  const perOf = (cat: FabricCat, id: string): string => pers[`${cat}:${id}`] ?? defaultPerFor(cat);
  const setPerOf = (cat: FabricCat, id: string) => (raw: string) => {
    if (/^\d*\.?\d{0,2}$/.test(raw)) setPers((s) => ({ ...s, [`${cat}:${id}`]: raw }));
  };

  const topLines = useMemo(() => topIds.flatMap((id) => buildLines(id, 'top', perOf('top', id))), [topIds, pers, lotsByInward, used, useM]); // eslint-disable-line
  const botLines = useMemo(() => botIds.flatMap((id) => buildLines(id, 'bottom', perOf('bottom', id))), [botIds, pers, lotsByInward, used, useM]); // eslint-disable-line

  const totalPcs = [...topLines, ...botLines].reduce((a, l) => a + l.pieces, 0);

  const save = async () => {
    setErr(null);
    if (!designNo.trim()) return setErr(t('Enter the design no.'));
    const lines = [...topLines, ...botLines];
    if (lines.length === 0) return setErr(t('Pick cloth that yields at least one piece'));

    setBusy(true);
    try {
      await createChallan({
        jobType: 'pending', // neutral — assigned later via an add-on
        chDate,
        designNo,
        challanNo: '', // auto-assigned from the series
        returnDate: returnDate || null,
        cuttingType: '',
        jobberId: null,
        lengthInch: lengthInch ? parseFloat(lengthInch) : null,
        astar,
        topCut: topLines.length ? topLines[0].metresPerPiece : null,
        bottomCut: botLines.length ? botLines[0].metresPerPiece : null,
        challanPhoto,
        sampleRequired: false,
        lines,
      });
      toast.show(t('Challan saved — assign it under Add-on task'));
      onSaved();
    } catch (e: any) {
      setBusy(false);
      if (e?.code === '23505') toast.show(t('A challan with this number already exists.'), { error: true });
      else toast.show(e?.message ?? `${e}`, { error: true });
    }
  };

  // Rendered via plain function calls (not as components) so inputs keep focus across re-renders.
  const renderSide = (
    cat: FabricCat,
    title: string,
    addLabel: string,
    options: { value: string; label: string }[],
    ids: string[],
    setIds: (f: (s: string[]) => string[]) => void,
  ) => {
    const labelOf = (id: string) => options.find((o) => o.value === id)?.label ?? id;
    const available = options.filter((o) => !ids.includes(o.value));
    return (
      <div className="rounded-lg border border-line p-3">
        <h4 className="mb-2 font-head text-sm font-bold text-ink">{title}</h4>
        {options.length === 0 && ids.length === 0 ? (
          <p className="text-sm text-muted">{t('No cloth in hand for this.')}</p>
        ) : (
          <div className="space-y-3">
            {ids.map((id) => renderBlock(cat, id, labelOf(id), () => setIds((s) => s.filter((x) => x !== id))))}
            {available.length > 0 && (
              <Select
                key={`add-${cat}-${ids.length}`}
                value=""
                onChange={(e) => {
                  const v = e.target.value;
                  if (v) setIds((s) => (s.includes(v) ? s : [...s, v]));
                }}
                placeholder={`+ ${addLabel}`}
                options={available}
              />
            )}
          </div>
        )}
      </div>
    );
  };

  const renderBlock = (cat: FabricCat, id: string, label: string, onRemove: () => void) => {
    const per = perOf(cat, id);
    const perNum = parseFloat(per);
    const sel = lotsOf(id);
    return (
      <div key={`${cat}:${id}`} className="rounded-lg border border-line p-3">
        <div className="flex items-end gap-2">
          <div className="min-w-0 flex-1 truncate pb-3 text-sm font-semibold text-ink">{label}</div>
          <div className="w-24">
            <Input label={t('Cut (m/pc)')} inputMode="decimal" value={per} onChange={(e) => setPerOf(cat, id)(e.target.value)} />
          </div>
          <Button type="button" variant="outline" className="h-11" onClick={onRemove} aria-label={t('Remove')}>
            ✕
          </Button>
        </div>
        {sel.length > 0 && (
              <div className="mt-3 space-y-3">
                {sel.map((lot) => {
                  const bal = balance(lot);
                  const c = cutFor(bal, perNum, useMetresFor(lot.id));
                  return (
                    <div key={lot.id} className="rounded-lg border border-line bg-surface-2 p-3">
                      <div className="flex items-center justify-between">
                        <span className="font-semibold text-ink">{lot.colour || t('Colour')}</span>
                        <span className="text-sm text-muted">{numStr(bal)} m {t('left')}</span>
                      </div>
                      <div className="mt-2">
                        <Input
                          label={t('Metres to use (optional)')}
                          placeholder={t('whole lot')}
                          inputMode="decimal"
                          value={useM[lot.id] ?? ''}
                          onChange={(e) => setUse(lot.id)(e.target.value)}
                        />
                      </div>
                      <div className="mt-2 text-sm">
                        {!(perNum > 0) ? (
                          <p className="text-muted">{t('Enter the metres per piece.')}</p>
                        ) : c.total < 1 ? (
                          <p className="text-warning">{t('No full piece at this cut.')}</p>
                        ) : (
                          <>
                            <p className="font-semibold text-ink">
                              {SIZE_LABELS.map((s, i) => `${s} ${c.sizes[i]}`).join(' · ')} = {' '}
                              <span className="text-primary">{c.total}</span> {t('pcs')}
                            </p>
                            <p className="text-muted">
                              {numStr(c.used)} m {t('used')} · {numStr(c.left)} m {t('left')}
                            </p>
                          </>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
      </div>
    );
  };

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
        <div className="grid gap-4 sm:grid-cols-2">
          <Input label={t('Design no.')} value={designNo} onChange={(e) => setDesignNo(e.target.value)} />
          <div className="flex flex-col justify-end">
            <p className="pb-2 text-xs text-muted">{t('Challan number is assigned automatically.')}</p>
          </div>
          <Input label={t('Challan date')} type="date" value={chDate} onChange={(e) => setChDate(e.target.value)} />
          <Input label={t('Return date')} type="date" value={returnDate} onChange={(e) => setReturnDate(e.target.value)} />
          <Input label={t('Length (inch)')} inputMode="decimal" value={lengthInch} onChange={(e) => setLengthInch(e.target.value.replace(/[^\d.]/g, ''))} />
          <Input label={t('Astar')} value={astar} onChange={(e) => setAstar(e.target.value)} />
        </div>

        <p className="text-xs text-muted">
          {t('After saving, assign this challan to Factory or a jobber under Add-on task.')}
        </p>

        <PhotoField
          label={t('Challan photo (optional)')}
          previewUrl={challanPhotoPreview}
          onPicked={(blob, preview) => { setChallanPhoto(blob); setChallanPhotoPreview(preview); }}
        />

        <Select
          label={t('Cut pattern (optional)')}
          value={patternId}
          onChange={(e) => pickPattern(e.target.value)}
          options={[
            { value: '', label: t('None') },
            ...patterns.map((p) => ({
              value: p.id,
              label: `${p.name} (${p.topCut ?? '-'} / ${p.bottomCut ?? '-'})`,
            })),
          ]}
        />

        {renderSide('top', t('Top material'), t('Add top material'), topOptions, topIds, setTopIds)}
        {renderSide('bottom', t('Bottom material'), t('Add bottom material'), botOptions, botIds, setBotIds)}

        {err && <p className="text-sm font-medium text-danger">{err}</p>}
        <p className="text-xs text-muted">{SIZE_LABELS.join(' / ')} — {t('pieces are split as evenly as possible, earlier sizes first.')}</p>
      </div>
    </Dialog>
  );
}
