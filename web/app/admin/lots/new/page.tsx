'use client';

import { useMemo, useState } from 'react';
import { useRouter } from 'next/navigation';
import { useWorkers, usePatterns } from '@/lib/hooks/data';
import { useT } from '@/lib/i18n/context';
import { createLot } from '@/lib/db/lots';
import { uploadFile, newUuid, BUCKETS } from '@/lib/db/storage';
import type { LotDraft, LotDraftGroup } from '@/lib/types';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { Button } from '@/components/ui/Button';
import { useToast } from '@/components/ui/Toast';
import { PhotoField } from '@/components/PhotoField';
import { IconChevronLeft } from '@/components/icons';

const SIZES = ['S', 'M', 'L', 'XL', 'XXL'];

// qty[colourIdx][garment 0=top,1=pant][sizeIdx] as raw digit strings
type Qty = string[][][];
const emptyQty = (): Qty => [0, 1].map(() => [0, 1].map(() => SIZES.map(() => '')));

const n = (s: string) => parseInt(s.trim(), 10) || 0;

export default function NewLotPage() {
  const t = useT();
  const router = useRouter();
  const toast = useToast();
  const workers = useWorkers().data;
  const patterns = usePatterns().data;
  const masters = useMemo(
    () => (workers ?? []).filter((w) => w.isActive && w.types.includes('cut')),
    [workers],
  );

  const [blob, setBlob] = useState<Blob | null>(null);
  const [challan, setChallan] = useState('');
  const [design, setDesign] = useState('');
  const [masterId, setMasterId] = useState('');
  const [topPattern, setTopPattern] = useState('');
  const [pantPattern, setPantPattern] = useState('');
  const [colourNames, setColourNames] = useState(['', '']);
  const [qty, setQty] = useState<Qty>(emptyQty);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const total = (ci: number, g: number) => qty[ci][g].reduce((a, s) => a + n(s), 0);

  const setCell = (ci: number, g: number, si: number, v: string) =>
    setQty((prev) =>
      prev.map((c, i) =>
        i !== ci ? c : c.map((gr, j) => (j !== g ? gr : gr.map((x, k) => (k === si ? v.replace(/\D/g, '') : x)))),
      ),
    );

  const submit = async () => {
    if (busy) return;
    const topPieces = total(0, 0) + total(1, 0);
    const pantPieces = total(0, 1) + total(1, 1);
    const colour1 = colourNames[0].trim();
    const colour2 = colourNames[1].trim();
    let err: string | null = null;
    if (!blob) err = t('Please add a lot photo.');
    else if (!challan.trim()) err = t('Enter the challan number.');
    else if (!design.trim()) err = t('Enter the design number.');
    else if (!masterId) err = t('Select the cutting master.');
    else if (!colour1) err = t('Enter the name of Colour 1.');
    else if (topPieces + pantPieces === 0) err = t('Enter at least one size quantity.');
    else if (!colour2 && total(1, 0) + total(1, 1) > 0) err = t('Enter a name for Colour 2 or clear its quantities.');
    else if (topPieces > 0 && !topPattern) err = t('Select a Top pattern (tops have quantities).');
    else if (pantPieces > 0 && !pantPattern) err = t('Select a Pant pattern (pants have quantities).');
    if (err) {
      setError(err);
      return;
    }

    setError(null);
    setBusy(true);
    try {
      const colours = [colour1];
      if (colour2) colours.push(colour2);

      const groups: LotDraftGroup[] = [];
      for (let ci = 0; ci < colours.length; ci++) {
        for (let g = 0; g < 2; g++) {
          const sizes: Record<string, number> = {};
          SIZES.forEach((sz, si) => {
            const q = n(qty[ci][g][si]);
            if (q > 0) sizes[sz] = q;
          });
          if (Object.keys(sizes).length > 0) {
            groups.push({ colour: colours[ci], type: g === 0 ? 'top' : 'pant', sizes });
          }
        }
      }

      const path = await uploadFile(BUCKETS.lot, blob!, `lots/${newUuid()}.jpg`);
      const draft: LotDraft = {
        challanNo: challan.trim(),
        designNo: design.trim(),
        masterId,
        colours,
        photoUrl: path,
        patternTop: topPieces > 0 ? topPattern : null,
        patternPant: pantPieces > 0 ? pantPattern : null,
        groups,
      };
      const lot = await createLot(draft);
      toast.show(t('Lot created'));
      router.push(`/admin/lots/${lot.id}`);
    } catch (e: any) {
      const dup = e?.code === '23505' || /duplicate key|23505/i.test(String(e?.message ?? ''));
      const msg = dup ? t('Challan or design number already used.') : e?.message ?? `Could not create lot: ${e}`;
      setError(msg);
      toast.show(msg, { error: true });
    } finally {
      setBusy(false);
    }
  };

  const sizeRow = (ci: number, g: number) => (
    <div className="grid grid-cols-5 gap-2">
      {SIZES.map((sz, si) => (
        <label key={sz} className="block">
          <span className="mb-1 block text-center text-xs font-bold text-muted">{sz}</span>
          <input
            inputMode="numeric"
            value={qty[ci][g][si]}
            onChange={(e) => setCell(ci, g, si, e.target.value)}
            placeholder="0"
            className="w-full rounded-md border border-transparent bg-field px-1 py-3 text-center text-ink outline-none transition placeholder:text-muted/60 focus:border-primary focus:ring-2 focus:ring-primary/30"
          />
        </label>
      ))}
    </div>
  );

  const colourBlock = (ci: number) => (
    <Card className="space-y-4">
      <Input
        label={ci === 0 ? t('Colour 1 *') : t('Colour 2 (optional)')}
        value={colourNames[ci]}
        onChange={(e) => setColourNames((p) => p.map((x, i) => (i === ci ? e.target.value : x)))}
        className="capitalize"
      />
      {[0, 1].map((g) => (
        <div key={g}>
          <div className="mb-1.5 flex items-center justify-between text-sm font-semibold text-muted">
            <span>{g === 0 ? t('Tops') : t('Pants')}</span>
            {total(ci, g) > 0 && <span className="text-primary">{total(ci, g)}</span>}
          </div>
          {sizeRow(ci, g)}
        </div>
      ))}
    </Card>
  );

  const patternOpts = [{ value: '', label: t('None') }, ...(patterns ?? []).map((p) => ({ value: p.id, label: p.name }))];

  return (
    <div className="mx-auto max-w-3xl">
      <PageHeader
        title={t('New lot')}
        back={
          <button
            type="button"
            onClick={() => router.push('/admin/lots')}
            className="rounded-md p-1.5 text-muted hover:bg-surface-2 hover:text-ink"
            aria-label={t('Back')}
          >
            <IconChevronLeft size={22} />
          </button>
        }
      />

      <div className="space-y-4">
        <Card className="space-y-4">
          <PhotoField label={t('Lot photo')} required onPicked={(b) => setBlob(b)} />
          <div className="grid gap-4 sm:grid-cols-2">
            <Input label={t('Challan number *')} value={challan} onChange={(e) => setChallan(e.target.value)} />
            <Input label={t('Design number *')} value={design} onChange={(e) => setDesign(e.target.value)} />
          </div>
          <Select
            label={t('Cutting master *')}
            value={masterId}
            onChange={(e) => setMasterId(e.target.value)}
            options={masters.map((w) => ({ value: w.id, label: w.fullName }))}
            placeholder={t('Select')}
          />
          <div className="grid gap-4 sm:grid-cols-2">
            <Select label={t('Top pattern')} value={topPattern} onChange={(e) => setTopPattern(e.target.value)} options={patternOpts} />
            <Select label={t('Pant pattern')} value={pantPattern} onChange={(e) => setPantPattern(e.target.value)} options={patternOpts} />
          </div>
        </Card>

        <SectionTitle>{t('Colours & quantities')}</SectionTitle>
        <div className="grid gap-4 md:grid-cols-2">
          {colourBlock(0)}
          {colourBlock(1)}
        </div>

        {error && (
          <p className="rounded-md bg-danger-bg px-4 py-3 text-sm font-semibold text-danger" role="alert">
            {error}
          </p>
        )}

        <div className="flex flex-col-reverse gap-3 pt-2 sm:flex-row sm:justify-end">
          <Button variant="outline" size="lg" onClick={() => router.push('/admin/lots')} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button size="lg" busy={busy} onClick={submit} className="sm:min-w-[200px]">
            {t('Create lot')}
          </Button>
        </div>
      </div>
    </div>
  );
}
