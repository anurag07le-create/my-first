'use client';

import { useEffect, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Dialog } from '@/components/ui/Dialog';
import { StatusPill } from '@/components/ui/Badge';
import { Segmented } from '@/components/ui/Segmented';
import { LoadingView } from '@/components/ui/Spinner';
import { IconTrash } from '@/components/icons';
import { useToast } from '@/components/ui/Toast';
import { useT } from '@/lib/i18n/context';
import {
  listDupattaStock,
  addDupattaStock,
  deleteDupattaStock,
  listDupattaDying,
  createDupattaDying,
  receiveDupattaDying,
  deleteDupattaDying,
  listDupattaAttach,
  createDupattaAttach,
  listDupattaEligibleChallans,
  type DupattaStock,
  type DupattaDying,
  type DupattaAttach,
  type DupattaEligibleChallan,
} from '@/lib/db/dupatta';

type Tab = 'stock' | 'dying' | 'attach';

export default function DupattaPage() {
  const t = useT();
  const toast = useToast();
  const [tab, setTab] = useState<Tab>('stock');
  const [stock, setStock] = useState<DupattaStock[] | null>(null);
  const [dying, setDying] = useState<DupattaDying[]>([]);
  const [attach, setAttach] = useState<DupattaAttach[]>([]);
  const [challans, setChallans] = useState<DupattaEligibleChallan[]>([]);
  const [addStock, setAddStock] = useState(false);
  const [sendDye, setSendDye] = useState(false);

  const reload = () => {
    listDupattaStock().then(setStock).catch(() => setStock([]));
    listDupattaDying().then(setDying).catch(() => setDying([]));
    listDupattaAttach().then(setAttach).catch(() => setAttach([]));
    listDupattaEligibleChallans().then(setChallans).catch(() => setChallans([]));
  };
  useEffect(() => {
    reload();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const err = (e: any) => toast.show(e?.message ?? String(e), { error: true });

  const rawIn = (stock ?? []).reduce((a, s) => a + s.pieces, 0);
  const sent = dying.reduce((a, d) => a + d.piecesSent, 0);
  const dyedBack = dying.reduce((a, d) => a + (d.piecesReceived ?? 0), 0);
  const attached = attach.reduce((a, d) => a + d.pieces, 0);
  const rawAvail = rawIn - sent;
  const inDying = Math.max(0, sent - dyedBack);
  const dyedAvail = dyedBack - attached;
  const attachByChallan: Record<string, number> = {};
  for (const a of attach) if (a.challanId) attachByChallan[a.challanId] = (attachByChallan[a.challanId] ?? 0) + a.pieces;

  const receive = async (d: DupattaDying) => {
    const v = window.prompt(`${t('Pieces dyed')} (${t('Sent')} ${d.piecesSent})`, String(d.piecesSent));
    if (v == null) return;
    const n = parseInt(v, 10);
    if (!(n > 0)) return;
    try {
      await receiveDupattaDying(d.id, n);
      toast.show(t('Received dyed'));
      reload();
    } catch (e) {
      err(e);
    }
  };

  const doAttach = async (c: DupattaEligibleChallan) => {
    if (dyedAvail <= 0) return toast.show(t('No dyed dupattas available.'), { error: true });
    const v = window.prompt(`${t('Attach dupatta')} · ${t('available')} ${dyedAvail}`, '');
    if (v == null) return;
    const n = parseInt(v, 10);
    if (!(n > 0)) return;
    if (n > dyedAvail) return toast.show(`${t('Only')} ${dyedAvail} ${t('available')}`, { error: true });
    try {
      await createDupattaAttach({ challanId: c.id, lotId: c.lotId, designNo: c.designNo, pieces: n });
      toast.show(t('Dupatta attached'));
      reload();
    } catch (e) {
      err(e);
    }
  };

  const del = async (fn: () => Promise<void>) => {
    if (typeof window !== 'undefined' && !window.confirm(t('Delete this?'))) return;
    try {
      await fn();
      toast.show(t('Deleted'));
      reload();
    } catch (e) {
      err(e);
    }
  };

  return (
    <div className="space-y-4 p-4 md:p-6">
      <PageHeader title={t('Dupatta')} subtitle={t('Stock, dying and attaching to challans')} />

      <Card>
        <div className="grid grid-cols-3 gap-2 text-center">
          <Stat label={t('Raw available')} value={rawAvail} cls="text-primary" />
          <Stat label={t('In dying')} value={inDying} cls="text-warning" />
          <Stat label={t('Dyed available')} value={dyedAvail} cls="text-success" />
        </div>
      </Card>

      <Segmented
        value={tab}
        onChange={(v) => setTab(v as Tab)}
        options={[
          { value: 'stock', label: t('Stock') },
          { value: 'dying', label: t('Dying') },
          { value: 'attach', label: t('Attach') },
        ]}
      />

      {stock == null ? (
        <LoadingView />
      ) : tab === 'stock' ? (
        <div className="space-y-3">
          <Button onClick={() => setAddStock(true)}>{t('Add stock')}</Button>
          {stock.length === 0 ? (
            <Card><p className="text-sm text-muted">{t('No dupatta stock yet.')}</p></Card>
          ) : (
            stock.map((s) => (
              <Card key={s.id} className="flex items-center justify-between gap-2">
                <span className="font-semibold text-ink">
                  {[s.designNo && `${t('Design')} ${s.designNo}`, s.colour].filter(Boolean).join(' · ') || t('Dupatta')}
                </span>
                <span className="flex items-center gap-2">
                  <b>{s.pieces} {t('pcs')}</b>
                  <button className="text-danger" onClick={() => del(() => deleteDupattaStock(s.id))} aria-label={t('Delete')}>
                    <IconTrash size={16} />
                  </button>
                </span>
              </Card>
            ))
          )}
        </div>
      ) : tab === 'dying' ? (
        <div className="space-y-3">
          <Button onClick={() => setSendDye(true)}>{t('Send for dying')}</Button>
          {dying.length === 0 ? (
            <Card><p className="text-sm text-muted">{t('No dying challans yet.')}</p></Card>
          ) : (
            dying.map((d) => (
              <Card key={d.id} className="space-y-1">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-semibold text-ink">
                    {[d.dyer, d.designNo && `${t('Design')} ${d.designNo}`, d.colour].filter(Boolean).join(' · ')}
                  </span>
                  <StatusPill fg={d.isReceived ? '#059669' : '#B45309'} bg={d.isReceived ? '#D1FAE5' : '#FEF3C7'}>
                    {d.isReceived ? t('Dyed') : t('At dyer')}
                  </StatusPill>
                </div>
                <p className="text-sm text-muted">
                  {d.isReceived
                    ? `${t('Sent')} ${d.piecesSent} → ${t('dyed')} ${d.piecesReceived ?? 0}`
                    : `${t('Sent')} ${d.piecesSent}`}
                </p>
                <div className="flex items-center gap-2">
                  {!d.isReceived && <Button size="sm" onClick={() => receive(d)}>{t('Receive dyed')}</Button>}
                  <button className="ml-auto text-danger" onClick={() => del(() => deleteDupattaDying(d.id))} aria-label={t('Delete')}>
                    <IconTrash size={16} />
                  </button>
                </div>
              </Card>
            ))
          )}
        </div>
      ) : (
        <div className="space-y-3">
          <p className="text-sm text-muted">{t('Attach dyed dupattas to a lot / challan:')}</p>
          {challans.length === 0 ? (
            <Card><p className="text-sm text-muted">{t('No eligible lots or challans right now.')}</p></Card>
          ) : (
            challans.map((c) => (
              <Card key={c.id} className="space-y-1">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-semibold text-ink">
                    {t('Ch')}. {c.challanNo || '-'} · {t('Design')} {c.designNo || '-'}
                  </span>
                  {(attachByChallan[c.id] ?? 0) > 0 && (
                    <span className="text-sm font-semibold text-success">{attachByChallan[c.id]} {t('pcs')}</span>
                  )}
                </div>
                <p className="text-xs text-muted">
                  {c.lotId ? (c.closed ? t('Factory lot · completed') : t('Factory lot · in production')) : t('Outside / pending')}
                </p>
                <Button size="sm" variant="outline" onClick={() => doAttach(c)}>{t('Attach dupatta')}</Button>
              </Card>
            ))
          )}
        </div>
      )}

      <AddStockDialog
        open={addStock}
        onClose={() => setAddStock(false)}
        onSubmit={async (d) => {
          try {
            await addDupattaStock(d);
            toast.show(t('Dupatta stock added'));
            setAddStock(false);
            reload();
          } catch (e) {
            err(e);
          }
        }}
      />
      <SendDyeDialog
        open={sendDye}
        onClose={() => setSendDye(false)}
        onSubmit={async (d) => {
          try {
            await createDupattaDying(d);
            toast.show(t('Sent for dying'));
            setSendDye(false);
            reload();
          } catch (e) {
            err(e);
          }
        }}
      />
    </div>
  );
}

function Stat({ label, value, cls }: { label: string; value: number; cls: string }) {
  return (
    <div>
      <div className={`text-xl font-extrabold ${cls}`}>{value}</div>
      <div className="text-[11px] text-muted">{label}</div>
    </div>
  );
}

function AddStockDialog({ open, onClose, onSubmit }: {
  open: boolean;
  onClose: () => void;
  onSubmit: (d: { designNo: string; colour: string; pieces: number; note: string | null }) => Promise<void>;
}) {
  const t = useT();
  const [designNo, setDesignNo] = useState('');
  const [colour, setColour] = useState('');
  const [pcs, setPcs] = useState('');
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    if (open) { setDesignNo(''); setColour(''); setPcs(''); setNote(''); }
  }, [open]);
  const n = parseInt(pcs, 10) || 0;
  const submit = async () => {
    setBusy(true);
    try { await onSubmit({ designNo: designNo.trim(), colour: colour.trim(), pieces: n, note: note.trim() || null }); }
    finally { setBusy(false); }
  };
  return (
    <Dialog open={open} onClose={busy ? () => {} : onClose} title={t('Add dupatta stock')} size="sm"
      footer={<div className="flex justify-end gap-2">
        <Button variant="outline" size="sm" disabled={busy} onClick={onClose}>{t('Cancel')}</Button>
        <Button size="sm" busy={busy} disabled={n <= 0} onClick={submit}>{t('Add')}</Button>
      </div>}>
      <div className="space-y-3">
        <Input label={t('Design number (optional)')} value={designNo} onChange={(e) => setDesignNo(e.target.value)} />
        <Input label={t('Colour (optional)')} value={colour} onChange={(e) => setColour(e.target.value)} />
        <Input label={t('Pieces')} inputMode="numeric" value={pcs} onChange={(e) => setPcs(e.target.value.replace(/\D/g, ''))} autoFocus />
        <Input label={t('Note (optional)')} value={note} onChange={(e) => setNote(e.target.value)} />
      </div>
    </Dialog>
  );
}

function SendDyeDialog({ open, onClose, onSubmit }: {
  open: boolean;
  onClose: () => void;
  onSubmit: (d: { dyer: string; designNo: string; colour: string; piecesSent: number; note: string | null }) => Promise<void>;
}) {
  const t = useT();
  const [dyer, setDyer] = useState('');
  const [designNo, setDesignNo] = useState('');
  const [colour, setColour] = useState('');
  const [pcs, setPcs] = useState('');
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    if (open) { setDyer(''); setDesignNo(''); setColour(''); setPcs(''); setNote(''); }
  }, [open]);
  const n = parseInt(pcs, 10) || 0;
  const valid = dyer.trim().length > 0 && n > 0;
  const submit = async () => {
    setBusy(true);
    try { await onSubmit({ dyer: dyer.trim(), designNo: designNo.trim(), colour: colour.trim(), piecesSent: n, note: note.trim() || null }); }
    finally { setBusy(false); }
  };
  return (
    <Dialog open={open} onClose={busy ? () => {} : onClose} title={t('Send dupatta for dying')} size="sm"
      footer={<div className="flex justify-end gap-2">
        <Button variant="outline" size="sm" disabled={busy} onClick={onClose}>{t('Cancel')}</Button>
        <Button size="sm" busy={busy} disabled={!valid} onClick={submit}>{t('Save')}</Button>
      </div>}>
      <div className="space-y-3">
        <Input label={t('Dyer name')} value={dyer} onChange={(e) => setDyer(e.target.value)} autoFocus />
        <Input label={t('Design number (optional)')} value={designNo} onChange={(e) => setDesignNo(e.target.value)} />
        <Input label={t('Colour (optional)')} value={colour} onChange={(e) => setColour(e.target.value)} />
        <Input label={t('Pieces')} inputMode="numeric" value={pcs} onChange={(e) => setPcs(e.target.value.replace(/\D/g, ''))} />
        <Input label={t('Note (optional)')} value={note} onChange={(e) => setNote(e.target.value)} />
      </div>
    </Dialog>
  );
}
