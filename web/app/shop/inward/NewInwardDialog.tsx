'use client';

import { useEffect, useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Segmented } from '@/components/ui/Segmented';
import { Select } from '@/components/ui/Select';
import { PhotoField } from '@/components/PhotoField';
import { useToast } from '@/components/ui/Toast';
import { IconPlus, IconTrash } from '@/components/icons';
import { useFabricTypes } from '@/lib/hooks/data';
import { addFabricType, createInward, parseLumps } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { todayStr, numStr } from '@/lib/format';
import { FABRIC_CATS, fabricCatLabel, round2, type FabricCat } from '@/lib/shopTypes';

interface ColourRow {
  colour: string;
  lumps: string;
}

export function NewInwardDialog({ open, onClose, onSaved }: { open: boolean; onClose: () => void; onSaved: () => void }) {
  const t = useT();
  const toast = useToast();
  const { data: fabrics } = useFabricTypes();

  const [inwDate, setInwDate] = useState(todayStr());
  const [party, setParty] = useState('');
  const [partyChallanNo, setPartyChallanNo] = useState('');
  const [partyBillNo, setPartyBillNo] = useState('');
  const [billDate, setBillDate] = useState('');
  const [cat, setCat] = useState<FabricCat>('top');
  const [fabricTypeId, setFabricTypeId] = useState('');
  const [addingFabric, setAddingFabric] = useState(false);
  const [newFabric, setNewFabric] = useState('');
  const [fabBusy, setFabBusy] = useState(false);
  const [photo, setPhoto] = useState<Blob | null>(null);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [rows, setRows] = useState<ColourRow[]>([{ colour: '', lumps: '' }]);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setInwDate(todayStr());
    setParty('');
    setPartyChallanNo('');
    setPartyBillNo('');
    setBillDate('');
    setCat('top');
    setFabricTypeId('');
    setAddingFabric(false);
    setNewFabric('');
    setPhoto(null);
    setPhotoPreview(null);
    setRows([{ colour: '', lumps: '' }]);
    setBusy(false);
    setErr(null);
  }, [open]);

  const catFabrics = fabrics.filter((f) => f.cat === cat);
  // Clear a fabric selection that no longer matches the chosen category.
  useEffect(() => {
    if (fabricTypeId && !catFabrics.some((f) => f.id === fabricTypeId)) setFabricTypeId('');
  }, [cat]); // eslint-disable-line

  const addFabric = async () => {
    const n = newFabric.trim();
    if (!n) return;
    setFabBusy(true);
    try {
      await addFabricType(n, cat);
      const match = fabrics.find((f) => f.cat === cat && f.name.toLowerCase() === n.toLowerCase());
      if (match) setFabricTypeId(match.id);
      setNewFabric('');
      setAddingFabric(false);
      toast.show(t('Fabric added'));
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setFabBusy(false);
    }
  };

  const setRow = (i: number, patch: Partial<ColourRow>) =>
    setRows((rs) => rs.map((r, j) => (j === i ? { ...r, ...patch } : r)));
  const addRow = () => setRows((rs) => [...rs, { colour: '', lumps: '' }]);
  const removeRow = (i: number) => setRows((rs) => (rs.length > 1 ? rs.filter((_, j) => j !== i) : rs));

  const save = async () => {
    setErr(null);
    if (!party.trim()) return setErr(t('Enter the party name'));
    if (!fabricTypeId) return setErr(t('Pick a fabric'));
    const colours = rows
      .map((r) => ({ colour: r.colour.trim(), rolls: parseLumps(r.lumps) }))
      .filter((r) => r.colour && r.rolls.length)
      .map((r) => ({ colour: r.colour, rolls: r.rolls, metres: round2(r.rolls.reduce((a, b) => a + b, 0)) }));
    if (colours.length === 0) return setErr(t('Add at least one colour with metres'));

    setBusy(true);
    try {
      await createInward({
        inwDate,
        party,
        partyChallanNo,
        partyBillNo,
        billDate: billDate || null,
        fabricTypeId,
        photo,
        colours,
      });
      toast.show(t('Stock added'));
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
      title={t('New stock inward')}
      size="lg"
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onClose} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button onClick={save} busy={busy}>
            {t('Save inward')}
          </Button>
        </div>
      }
    >
      <div className="space-y-4">
        <div className="grid gap-4 sm:grid-cols-2">
          <Input label={t('Inward date')} type="date" value={inwDate} onChange={(e) => setInwDate(e.target.value)} />
          <Input label={t('Party')} value={party} onChange={(e) => setParty(e.target.value)} />
          <Input label={t('Party challan no.')} value={partyChallanNo} onChange={(e) => setPartyChallanNo(e.target.value)} />
          <Input label={t('Party bill no.')} value={partyBillNo} onChange={(e) => setPartyBillNo(e.target.value)} />
          <Input label={t('Bill date')} type="date" value={billDate} onChange={(e) => setBillDate(e.target.value)} />
        </div>

        <div>
          <span className="mb-1.5 block text-[13px] font-semibold text-ink-2">{t('Category')}</span>
          <Segmented value={cat} onChange={(v) => setCat(v as FabricCat)} options={FABRIC_CATS.map((c) => ({ value: c, label: t(fabricCatLabel[c]) }))} />
        </div>

        <div>
          <div className="flex items-end gap-2">
            <div className="flex-1">
              <Select
                label={t('Fabric')}
                value={fabricTypeId}
                onChange={(e) => setFabricTypeId(e.target.value)}
                placeholder={t('Select a fabric')}
                options={catFabrics.map((f) => ({ value: f.id, label: f.name }))}
              />
            </div>
            <Button type="button" variant="outline" className="h-11" onClick={() => setAddingFabric((v) => !v)}>
              {t('New fabric')}
            </Button>
          </div>
          {addingFabric && (
            <div className="mt-2 flex items-end gap-2">
              <div className="flex-1">
                <Input placeholder={t('New fabric name')} value={newFabric} onChange={(e) => setNewFabric(e.target.value)} />
              </div>
              <Button type="button" className="h-11" busy={fabBusy} onClick={addFabric}>
                {t('Add')}
              </Button>
            </div>
          )}
        </div>

        <PhotoField label={t('Photo (optional)')} previewUrl={photoPreview} onPicked={(blob, preview) => { setPhoto(blob); setPhotoPreview(preview); }} />

        <div>
          <div className="mb-1.5 flex items-center justify-between">
            <span className="text-[13px] font-semibold text-ink-2">{t('Colours & lumps')}</span>
            <Button type="button" variant="ghost" size="sm" icon={<IconPlus size={16} />} onClick={addRow}>
              {t('Add colour')}
            </Button>
          </div>
          <div className="space-y-2">
            {rows.map((r, i) => {
              const total = round2(parseLumps(r.lumps).reduce((a, b) => a + b, 0));
              return (
                <div key={i} className="rounded-lg border border-line bg-surface-2 p-3">
                  <div className="flex gap-2">
                    <div className="w-32 shrink-0 sm:w-40">
                      <Input placeholder={t('Colour')} value={r.colour} onChange={(e) => setRow(i, { colour: e.target.value })} />
                    </div>
                    <div className="flex-1">
                      <Input placeholder={t('Lumps in metres, e.g. 85 86 99.75')} value={r.lumps} onChange={(e) => setRow(i, { lumps: e.target.value })} />
                    </div>
                    {rows.length > 1 && (
                      <button type="button" onClick={() => removeRow(i)} aria-label={t('Remove')} className="shrink-0 rounded-md px-2 text-muted hover:bg-danger/10 hover:text-danger">
                        <IconTrash size={16} />
                      </button>
                    )}
                  </div>
                  <div className="mt-1.5 text-right text-xs text-muted">
                    {t('Total')}: <span className="font-bold text-primary">{numStr(total)} m</span>
                  </div>
                </div>
              );
            })}
          </div>
        </div>

        {err && <p className="text-sm font-medium text-danger">{err}</p>}
      </div>
    </Dialog>
  );
}
