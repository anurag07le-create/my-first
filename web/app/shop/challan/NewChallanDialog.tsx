'use client';

import { useEffect, useMemo, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Segmented } from '@/components/ui/Segmented';
import { Select } from '@/components/ui/Select';
import { PhotoField } from '@/components/PhotoField';
import { useToast } from '@/components/ui/Toast';
import { useFabricTypes, useRawInward, useRawJobbers, useRawLots, useUsedByLot, useWorkers, usePatterns } from '@/lib/hooks/data';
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
  const { data: jobbers } = useRawJobbers();
  const { data: workers } = useWorkers();
  const { data: patterns } = usePatterns();
  const masters = useMemo(() => workers.filter((w) => w.isActive && w.types.includes('cut')), [workers]);
  const used = useUsedByLot();

  const [jobType, setJobType] = useState<JobType>('outside');
  const [chDate, setChDate] = useState(todayStr());
  const [designNo, setDesignNo] = useState('');
  const [returnDate, setReturnDate] = useState(returnDefault());
  const [jobberId, setJobberId] = useState('');
  const [masterId, setMasterId] = useState(''); // Factory: cutting master (worker)
  const [topPattern, setTopPattern] = useState('');
  const [pantPattern, setPantPattern] = useState('');
  const [addingJobber, setAddingJobber] = useState(false);
  const [newJobber, setNewJobber] = useState('');
  const [jobBusy, setJobBusy] = useState(false);
  const [lengthInch, setLengthInch] = useState('');
  const [astar, setAstar] = useState('');
  const [topIds, setTopIds] = useState<string[]>([]); // selected top inwards (each its own block)
  const [botIds, setBotIds] = useState<string[]>([]);
  const [pers, setPers] = useState<Record<string, string>>({}); // `${cat}:${inwardId}` -> cut (m/pc)
  const [useM, setUseM] = useState<Record<string, string>>({}); // rawLotId -> "metres to use"
  const [challanPhoto, setChallanPhoto] = useState<Blob | null>(null); // optional, both job types
  const [challanPhotoPreview, setChallanPhotoPreview] = useState<string | null>(null);
  const [sampleRequired, setSampleRequired] = useState(false); // Factory: hold lot until sample approved
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setJobType('outside');
    setChDate(todayStr());
    setDesignNo('');
    setReturnDate(returnDefault());
    setJobberId('');
    setMasterId('');
    setTopPattern('');
    setPantPattern('');
    setAddingJobber(false);
    setNewJobber('');
    setLengthInch('');
    setAstar('');
    setTopIds([]);
    setBotIds([]);
    setPers({});
    setUseM({});
    setChallanPhoto(null);
    setChallanPhotoPreview(null);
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

  const perOf = (cat: FabricCat, id: string): string => pers[`${cat}:${id}`] ?? String(DEFAULT_PER_PIECE[cat]);
  const setPerOf = (cat: FabricCat, id: string) => (raw: string) => {
    if (/^\d*\.?\d{0,2}$/.test(raw)) setPers((s) => ({ ...s, [`${cat}:${id}`]: raw }));
  };

  const topLines = useMemo(() => topIds.flatMap((id) => buildLines(id, 'top', perOf('top', id))), [topIds, pers, lotsByInward, used, useM]); // eslint-disable-line
  const botLines = useMemo(() => botIds.flatMap((id) => buildLines(id, 'bottom', perOf('bottom', id))), [botIds, pers, lotsByInward, used, useM]); // eslint-disable-line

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
      toast.show(t('Name added'));
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setJobBusy(false);
    }
  };

  const save = async () => {
    setErr(null);
    if (!designNo.trim()) return setErr(t('Enter the design no.'));
    const isFactory = jobType === 'factory';
    if (!isFactory && !jobberId) return setErr(t("Pick the jobber's name first."));
    const lines = [...topLines, ...botLines];
    if (lines.length === 0) return setErr(t('Pick cloth that yields at least one piece'));
    if (isFactory) {
      if (!masterId) return setErr(t('Select the cutting master.'));
      if (topLines.length > 0 && !topPattern) return setErr(t('Select a Top pattern (tops have quantities).'));
      if (botLines.length > 0 && !pantPattern) return setErr(t('Select a Pant pattern (pants have quantities).'));
    }

    setBusy(true);
    try {
      await createChallan({
        jobType,
        chDate,
        designNo,
        challanNo: '', // auto-assigned from the series
        returnDate: returnDate || null,
        cuttingType: jobType === 'factory' ? 'Shop cutting' : '',
        jobberId: isFactory ? null : jobberId || null, // outside = jobber; factory has none
        masterId: isFactory ? masterId || null : null,
        patternTop: isFactory ? topPattern || null : null,
        patternPant: isFactory ? pantPattern || null : null,
        lengthInch: lengthInch ? parseFloat(lengthInch) : null,
        astar,
        topCut: topLines.length ? topLines[0].metresPerPiece : null,
        bottomCut: botLines.length ? botLines[0].metresPerPiece : null,
        challanPhoto,
        sampleRequired: jobType === 'factory' && sampleRequired,
        lines,
      });
      toast.show(jobType === 'factory' ? t('Factory challan saved — lot created') : t('Challan created'));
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
        <Segmented
          value={jobType}
          onChange={(v) => setJobType(v as JobType)}
          options={[
            { value: 'outside', label: t('Outside Job') },
            { value: 'factory', label: t('Factory') },
          ]}
        />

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

        {jobType === 'factory' && (
          <>
            <p className="text-sm font-semibold text-muted">{t('Cutting: Shop cutting')}</p>
            <label className="flex cursor-pointer items-start gap-2.5 rounded-lg border border-line bg-surface-2 p-3">
              <input
                type="checkbox"
                checked={sampleRequired}
                onChange={(e) => setSampleRequired(e.target.checked)}
                className="mt-0.5 h-4 w-4 accent-primary"
              />
              <span>
                <span className="block text-sm font-semibold text-ink">{t('Sample approval required')}</span>
                <span className="block text-xs text-muted">{t('Hold the lot in cutting until a sample is approved before stitching.')}</span>
              </span>
            </label>
          </>
        )}

        {jobType === 'factory' ? (
          <div className="space-y-3">
            <Select
              label={t('Cutting master')}
              value={masterId}
              onChange={(e) => setMasterId(e.target.value)}
              placeholder={t('Select name')}
              options={masters.map((w) => ({ value: w.id, label: w.fullName }))}
            />
            <Select
              label={t('Top pattern')}
              value={topPattern}
              onChange={(e) => setTopPattern(e.target.value)}
              options={[{ value: '', label: t('None') }, ...patterns.map((p) => ({ value: p.id, label: p.name }))]}
            />
            <Select
              label={t('Pant pattern')}
              value={pantPattern}
              onChange={(e) => setPantPattern(e.target.value)}
              options={[{ value: '', label: t('None') }, ...patterns.map((p) => ({ value: p.id, label: p.name }))]}
            />
          </div>
        ) : (
        <div>
          <div className="flex items-end gap-2">
            <div className="flex-1">
              <Select
                label={t("Jobber's name")}
                value={jobberId}
                onChange={(e) => setJobberId(e.target.value)}
                placeholder={t('Select name')}
                options={jobbers.map((j) => ({ value: j.id, label: j.name }))}
              />
            </div>
            <Button type="button" variant="outline" className="h-11" onClick={() => setAddingJobber((v) => !v)}>
              {t('Add name')}
            </Button>
          </div>
          {addingJobber && (
            <div className="mt-2 flex items-end gap-2">
              <div className="flex-1">
                <Input placeholder={t('New name')} value={newJobber} onChange={(e) => setNewJobber(e.target.value)} />
              </div>
              <Button type="button" className="h-11" busy={jobBusy} onClick={addJobber}>
                {t('Add')}
              </Button>
            </div>
          )}
        </div>
        )}

        <PhotoField
          label={t('Challan photo (optional)')}
          previewUrl={challanPhotoPreview}
          onPicked={(blob, preview) => { setChallanPhoto(blob); setChallanPhotoPreview(preview); }}
        />

        {renderSide('top', t('Top material'), t('Add top material'), topOptions, topIds, setTopIds)}
        {renderSide('bottom', t('Bottom material'), t('Add bottom material'), botOptions, botIds, setBotIds)}

        {err && <p className="text-sm font-medium text-danger">{err}</p>}
        <p className="text-xs text-muted">{SIZE_LABELS.join(' / ')} — {t('pieces are split as evenly as possible, earlier sizes first.')}</p>
      </div>
    </Dialog>
  );
}
