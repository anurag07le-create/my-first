'use client';

import { useEffect, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Dialog } from '@/components/ui/Dialog';
import { StatusPill } from '@/components/ui/Badge';
import { LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconPlus } from '@/components/icons';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { dateOnly } from '@/lib/format';
import { isAdmin } from '@/lib/types';
import { listHandwork, createOutsideWork, receiveOutsideWork, deleteOutsideWork, type OutsideWork } from '@/lib/db/outsideWork';
import { IconTrash } from '@/components/icons';

const piecesByColour = (m: Record<string, number>) =>
  Object.entries(m)
    .filter(([, v]) => v > 0)
    .map(([k, v]) => `${k}: ${v}`)
    .join(', ');

export default function HandworkPage() {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const [list, setList] = useState<OutsideWork[] | null>(null);
  const [adding, setAdding] = useState(false);
  const [receiving, setReceiving] = useState<OutsideWork | null>(null);

  const reload = () => listHandwork().then(setList).catch(() => setList([]));
  const del = async (w: OutsideWork) => {
    if (typeof window !== 'undefined' && !window.confirm(t('Delete this handwork challan? This cannot be undone.'))) return;
    try {
      await deleteOutsideWork(w.id);
      toast.show(t('Deleted'));
      reload();
    } catch (e: any) {
      toast.show(e?.message ?? String(e), { error: true });
    }
  };
  useEffect(() => {
    let on = true;
    listHandwork()
      .then((r) => on && setList(r))
      .catch(() => on && setList([]));
    return () => {
      on = false;
    };
  }, []);

  if (profile && !isAdmin(profile)) {
    return (
      <div className="p-6">
        <PageHeader title={t('Handwork')} />
        <Card>
          <p className="text-sm text-muted">{t('Only an admin can open Handwork.')}</p>
        </Card>
      </div>
    );
  }

  return (
    <div className="space-y-4 p-4 md:p-6">
      <PageHeader
        title={t('Handwork')}
        subtitle={t('Standalone outside / handwork job challans')}
        actions={
          <Button icon={<IconPlus size={18} />} onClick={() => setAdding(true)}>
            {t('New challan')}
          </Button>
        }
      />
      {list == null ? (
        <LoadingView />
      ) : list.length === 0 ? (
        <Card>
          <p className="text-sm text-muted">{t('No handwork challans yet. Tap “New challan”.')}</p>
        </Card>
      ) : (
        <div className="space-y-3">
          {list.map((w) => (
            <Card key={w.id} className="space-y-1">
              <div className="flex items-center justify-between gap-2">
                <span className="font-bold text-ink">
                  {[w.designNo ? `${t('Design')} ${w.designNo}` : '', w.party].filter(Boolean).join('  ·  ') ||
                    t('Handwork')}
                </span>
                <div className="flex items-center gap-2">
                  <StatusPill fg={w.isClosed ? '#059669' : '#B45309'} bg={w.isClosed ? '#D1FAE5' : '#FEF3C7'}>
                    {w.isClosed ? t('Closed') : t('Open')}
                  </StatusPill>
                  <button
                    type="button"
                    onClick={() => del(w)}
                    title={t('Delete')}
                    aria-label={t('Delete')}
                    className="rounded-md p-1.5 text-danger hover:bg-danger/10"
                  >
                    <IconTrash size={18} />
                  </button>
                </div>
              </div>
              {w.workType && <p className="text-sm text-muted">{w.workType}</p>}
              <p className="text-sm text-muted">
                {t('Sent')}: {piecesByColour(w.given)} ({w.givenTotal})
              </p>
              {w.isClosed && (
                <p className="text-sm text-success">
                  {t('Received')}: {piecesByColour(w.received)} ({w.receivedTotal})
                </p>
              )}
              <p className="text-sm text-muted">
                {[w.rate != null ? `${t('Rate')}: ₹${w.rate}` : '', w.dateOut ? dateOnly(new Date(w.dateOut)) : '']
                  .filter(Boolean)
                  .join('  ·  ')}
              </p>
              {!w.isClosed && (
                <Button size="sm" variant="outline" className="mt-2" onClick={() => setReceiving(w)}>
                  {t('Receive & close')}
                </Button>
              )}
            </Card>
          ))}
        </div>
      )}

      <HandworkDialog
        open={adding}
        onClose={() => setAdding(false)}
        onSubmit={async (draft) => {
          try {
            await createOutsideWork(draft);
            toast.show(t('Handwork challan created'));
            setAdding(false);
            reload();
          } catch (e: any) {
            toast.show(e?.message ?? String(e), { error: true });
          }
        }}
      />
      <ReceiveDialog
        open={receiving != null}
        given={receiving?.given ?? {}}
        onClose={() => setReceiving(null)}
        onSubmit={async (received) => {
          try {
            await receiveOutsideWork(receiving!.id, received);
            toast.show(t('Challan closed'));
            setReceiving(null);
            reload();
          } catch (e: any) {
            toast.show(e?.message ?? String(e), { error: true });
          }
        }}
      />
    </div>
  );
}

interface Draft {
  designNo: string;
  party: string;
  workType: string;
  given: Record<string, number>;
  rate: number | null;
  note: string | null;
  dateOut: string;
}

function HandworkDialog({
  open,
  onClose,
  onSubmit,
}: {
  open: boolean;
  onClose: () => void;
  onSubmit: (d: Draft) => Promise<void>;
}) {
  const t = useT();
  const [designNo, setDesignNo] = useState('');
  const [party, setParty] = useState('');
  const [workType, setWorkType] = useState('');
  const [rate, setRate] = useState('');
  const [note, setNote] = useState('');
  const [date, setDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [rows, setRows] = useState<{ colour: string; pcs: string }[]>([
    { colour: '', pcs: '' },
    { colour: '', pcs: '' },
  ]);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) {
      setDesignNo('');
      setParty('');
      setWorkType('');
      setRate('');
      setNote('');
      setDate(new Date().toISOString().slice(0, 10));
      setRows([
        { colour: '', pcs: '' },
        { colour: '', pcs: '' },
      ]);
    }
  }, [open]);

  const given: Record<string, number> = {};
  for (const r of rows) {
    const c = r.colour.trim();
    const q = parseInt(r.pcs.trim(), 10) || 0;
    if (c && q > 0) given[c] = (given[c] ?? 0) + q;
  }
  const total = Object.values(given).reduce((a, b) => a + b, 0);
  const valid = party.trim().length > 0 && total > 0;

  const setRow = (i: number, patch: Partial<{ colour: string; pcs: string }>) =>
    setRows((rs) => rs.map((r, j) => (j === i ? { ...r, ...patch } : r)));

  const submit = async () => {
    setBusy(true);
    try {
      await onSubmit({
        designNo: designNo.trim(),
        party: party.trim(),
        workType: workType.trim(),
        given,
        rate: rate.trim() ? Number(rate) : null,
        note: note.trim() || null,
        dateOut: date,
      });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={t('New handwork challan')}
      size="sm"
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" size="sm" disabled={busy} onClick={onClose}>
            {t('Cancel')}
          </Button>
          <Button size="sm" busy={busy} disabled={!valid} onClick={submit}>
            {t('Save')}
          </Button>
        </div>
      }
    >
      <div className="space-y-3">
        <Input label={t('Design number')} value={designNo} onChange={(e) => setDesignNo(e.target.value)} />
        <Input label={t('Jobber / party name')} value={party} onChange={(e) => setParty(e.target.value)} autoFocus />
        <Input
          label={t('Work type (optional)')}
          placeholder={t('Embroidery, handwork, computer…')}
          value={workType}
          onChange={(e) => setWorkType(e.target.value)}
        />
        <div className="space-y-2">
          <p className="text-sm font-semibold text-ink">{t('Pieces given, per colour')}</p>
          {rows.map((r, i) => (
            <div key={i} className="flex gap-2">
              <Input
                className="flex-1"
                placeholder={t('Colour')}
                value={r.colour}
                onChange={(e) => setRow(i, { colour: e.target.value })}
              />
              <Input
                className="w-24"
                inputMode="numeric"
                placeholder={t('Pieces')}
                value={r.pcs}
                onChange={(e) => setRow(i, { pcs: e.target.value.replace(/\D/g, '') })}
              />
            </div>
          ))}
          <Button
            variant="outline"
            size="sm"
            icon={<IconPlus size={16} />}
            onClick={() => setRows((rs) => [...rs, { colour: '', pcs: '' }])}
          >
            {t('Add colour')}
          </Button>
        </div>
        <div className="flex gap-2">
          <Input
            className="flex-1"
            label={t('Rate (optional)')}
            inputMode="decimal"
            value={rate}
            onChange={(e) => setRate(e.target.value.replace(/[^\d.]/g, ''))}
          />
          <Input
            className="flex-1"
            label={t('Date')}
            type="date"
            value={date}
            onChange={(e) => setDate(e.target.value)}
          />
        </div>
        <Input label={t('Note (optional)')} value={note} onChange={(e) => setNote(e.target.value)} />
        <p className="text-sm font-semibold text-ink">
          {t('Total')}: {total}
        </p>
      </div>
    </Dialog>
  );
}

function ReceiveDialog({
  open,
  given,
  onClose,
  onSubmit,
}: {
  open: boolean;
  given: Record<string, number>;
  onClose: () => void;
  onSubmit: (received: Record<string, number>) => Promise<void>;
}) {
  const t = useT();
  const [qty, setQty] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) {
      const init: Record<string, string> = {};
      for (const [k, v] of Object.entries(given)) init[k] = String(v);
      setQty(init);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open]);

  const received: Record<string, number> = {};
  for (const [k, v] of Object.entries(qty)) {
    const n = parseInt(v.trim(), 10) || 0;
    if (n > 0) received[k] = n;
  }
  const total = Object.values(received).reduce((a, b) => a + b, 0);

  const submit = async () => {
    setBusy(true);
    try {
      await onSubmit(received);
    } finally {
      setBusy(false);
    }
  };

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={t('Receive back')}
      size="sm"
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" size="sm" disabled={busy} onClick={onClose}>
            {t('Cancel')}
          </Button>
          <Button size="sm" busy={busy} onClick={submit}>
            {t('Save')}
          </Button>
        </div>
      }
    >
      <div className="space-y-2">
        <p className="text-sm font-semibold text-ink">{t('Pieces received, per colour')}</p>
        {Object.keys(given).map((c) => (
          <div key={c} className="flex items-center gap-2">
            <span className="flex-1 text-sm">
              {c} ({t('of')} {given[c]})
            </span>
            <Input
              className="w-24"
              inputMode="numeric"
              value={qty[c] ?? ''}
              onChange={(e) => setQty((q) => ({ ...q, [c]: e.target.value.replace(/\D/g, '') }))}
            />
          </div>
        ))}
        <p className="text-sm font-semibold text-ink">
          {t('Total')}: {total}
        </p>
      </div>
    </Dialog>
  );
}
