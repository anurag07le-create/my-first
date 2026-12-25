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
// One fabric within the receipt (a receipt can hold Top AND Bottom together).
interface Block {
  cat: FabricCat;
  fabricTypeId: string;
  rows: ColourRow[];
}
const emptyBlock = (cat: FabricCat): Block => ({ cat, fabricTypeId: '', rows: [{ colour: '', lumps: '' }] });

export function NewInwardDialog({ open, onClose, onSaved }: { open: boolean; onClose: () => void; onSaved: () => void }) {
  const t = useT();
  const toast = useToast();
  const { data: fabrics } = useFabricTypes();

  const [inwDate, setInwDate] = useState(todayStr());
  const [party, setParty] = useState('');
  const [partyChallanNo, setPartyChallanNo] = useState('');
  const [partyBillNo, setPartyBillNo] = useState('');
  const [billDate, setBillDate] = useState('');
  const [photo, setPhoto] = useState<Blob | null>(null);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [blocks, setBlocks] = useState<Block[]>([emptyBlock('top')]);
  const [addingFor, setAddingFor] = useState<number | null>(null);
  const [newFabric, setNewFabric] = useState('');
  const [fabBusy, setFabBusy] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setInwDate(todayStr());
    setParty('');
    setPartyChallanNo('');
    setPartyBillNo('');
    setBillDate('');
    setPhoto(null);
    setPhotoPreview(null);
    setBlocks([emptyBlock('top')]);
    setAddingFor(null);
    setNewFabric('');
    setBusy(false);
    setErr(null);
  }, [open]);

  const setBlock = (bi: number, patch: Partial<Block>) =>
    setBlocks((bs) => bs.map((b, j) => (j === bi ? { ...b, ...patch } : b)));
  const addBlock = () => setBlocks((bs) => [...bs, emptyBlock('bottom')]);
  const removeBlock = (bi: number) => setBlocks((bs) => (bs.length > 1 ? bs.filter((_, j) => j !== bi) : bs));
  const setRow = (bi: number, ri: number, patch: Partial<ColourRow>) =>
    setBlocks((bs) => bs.map((b, j) => (j === bi ? { ...b, rows: b.rows.map((r, k) => (k === ri ? { ...r, ...patch } : r)) } : b)));
  const addRow = (bi: number) => setBlocks((bs) => bs.map((b, j) => (j === bi ? { ...b, rows: [...b.rows, { colour: '', lumps: '' }] } : b)));
  const removeRow = (bi: number, ri: number) =>
    setBlocks((bs) => bs.map((b, j) => (j === bi ? { ...b, rows: b.rows.length > 1 ? b.rows.filter((_, k) => k !== ri) : b.rows } : b)));

  const addFabric = async (bi: number) => {
    const n = newFabric.trim();
    if (!n) return;
    const cat = blocks[bi].cat;
    setFabBusy(true);
    try {
      await addFabricType(n, cat);
      const match = fabrics.find((f) => f.cat === cat && f.name.toLowerCase() === n.toLowerCase());
      if (match) setBlock(bi, { fabricTypeId: match.id });
      setNewFabric('');
      setAddingFor(null);
      toast.show(t('Fabric added'));
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setFabBusy(false);
    }
  };

  const save = async () => {
    setErr(null);
    if (!party.trim()) return setErr(t('Enter the party name'));
    const blocksOut = blocks
      .map((b) => ({
        fabricTypeId: b.fabricTypeId,
        colours: b.rows
          .map((r) => ({ colour: r.colour.trim(), rolls: parseLumps(r.lumps) }))
          .filter((r) => r.colour && r.rolls.length)
          .map((r) => ({ colour: r.colour, rolls: r.rolls, metres: round2(r.rolls.reduce((a, b) => a + b, 0)) })),
      }))
      .filter((b) => b.colours.length);
    if (blocksOut.length === 0) return setErr(t('Add at least one colour with metres'));
    if (blocksOut.some((b) => !b.fabricTypeId)) return setErr(t('Pick a fabric for each material'));

    setBusy(true);
    try {
      await createInward({
        inwDate,
        party,
        partyChallanNo,
        partyBillNo,
        billDate: billDate || null,
        photo,
        blocks: blocksOut,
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

        <PhotoField label={t('Photo (optional)')} previewUrl={photoPreview} onPicked={(blob, preview) => { setPhoto(blob); setPhotoPreview(preview); }} />

        {blocks.map((b, bi) => {
          const catFabrics = fabrics.filter((f) => f.cat === b.cat);
          return (
            <div key={bi} className="rounded-xl border border-line bg-surface-2 p-4">
              <div className="mb-2 flex items-center justify-between">
                <span className="text-sm font-bold text-ink">{t('Material')} {bi + 1}</span>
                {blocks.length > 1 && (
                  <button type="button" onClick={() => removeBlock(bi)} aria-label={t('Remove')} className="rounded-md px-2 py-1 text-muted hover:bg-danger/10 hover:text-danger">
                    <IconTrash size={16} />
                  </button>
                )}
              </div>

              <div className="mb-3">
                <Segmented
                  value={b.cat}
                  onChange={(v) => setBlock(bi, { cat: v as FabricCat, fabricTypeId: '' })}
                  options={FABRIC_CATS.map((c) => ({ value: c, label: t(fabricCatLabel[c]) }))}
                />
              </div>

              <div className="flex items-end gap-2">
                <div className="flex-1">
                  <Select
                    label={t('Fabric')}
                    value={b.fabricTypeId}
                    onChange={(e) => setBlock(bi, { fabricTypeId: e.target.value })}
                    placeholder={t('Select a fabric')}
                    options={catFabrics.map((f) => ({ value: f.id, label: f.name }))}
                  />
                </div>
                <Button type="button" variant="outline" className="h-11" onClick={() => { setAddingFor(addingFor === bi ? null : bi); setNewFabric(''); }}>
                  {t('New fabric')}
                </Button>
              </div>
              {addingFor === bi && (
                <div className="mt-2 flex items-end gap-2">
                  <div className="flex-1">
                    <Input placeholder={t('New fabric name')} value={newFabric} onChange={(e) => setNewFabric(e.target.value)} />
                  </div>
                  <Button type="button" className="h-11" busy={fabBusy} onClick={() => addFabric(bi)}>
                    {t('Add')}
                  </Button>
                </div>
              )}

              <div className="mt-3">
                <div className="mb-1.5 flex items-center justify-between">
                  <span className="text-[13px] font-semibold text-ink-2">{t('Colours & lumps')}</span>
                  <Button type="button" variant="ghost" size="sm" icon={<IconPlus size={16} />} onClick={() => addRow(bi)}>
                    {t('Add colour')}
                  </Button>
                </div>
                <div className="space-y-2">
                  {b.rows.map((r, ri) => {
                    const parsed = parseLumps(r.lumps);
                    const total = round2(parsed.reduce((a, x) => a + x, 0));
                    const n = parsed.length;
                    return (
                      <div key={ri} className="rounded-lg border border-line bg-surface p-3">
                        <div className="flex gap-2">
                          <div className="w-32 shrink-0 sm:w-40">
                            <Input placeholder={t('Colour')} value={r.colour} onChange={(e) => setRow(bi, ri, { colour: e.target.value })} />
                          </div>
                          <div className="flex-1">
                            <Input placeholder={t('Lumps in metres, e.g. 85 86 99.75')} value={r.lumps} onChange={(e) => setRow(bi, ri, { lumps: e.target.value })} />
                          </div>
                          {b.rows.length > 1 && (
                            <button type="button" onClick={() => removeRow(bi, ri)} aria-label={t('Remove')} className="shrink-0 rounded-md px-2 text-muted hover:bg-danger/10 hover:text-danger">
                              <IconTrash size={16} />
                            </button>
                          )}
                        </div>
                        <div className="mt-1.5 text-right text-xs text-muted">
                          {n > 0 && <>{n} {t('lumps')} · </>}
                          <span className="font-bold text-primary">{numStr(total)} m</span>
                        </div>
                      </div>
                    );
                  })}
                </div>
              </div>
            </div>
          );
        })}

        <Button type="button" variant="outline" icon={<IconPlus size={16} />} onClick={addBlock}>
          {t('Add another fabric (Top / Bottom)')}
        </Button>

        {err && <p className="text-sm font-medium text-danger">{err}</p>}
      </div>
    </Dialog>
  );
}
