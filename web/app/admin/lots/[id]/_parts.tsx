'use client';

import { useEffect, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { Dialog } from '@/components/ui/Dialog';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { StatusPill } from '@/components/ui/Badge';
import { useToast } from '@/components/ui/Toast';
import { PhotoField } from '@/components/PhotoField';
import { SupaImage } from '@/components/SupaImage';
import { IconCheck, IconClose, IconClock, IconPlus } from '@/components/icons';
import { BUCKETS, newUuid, uploadFile } from '@/lib/db/storage';
import {
  createOutsideWork,
  outsideWorkForLot,
  receiveOutsideWork,
  type OutsideWork,
} from '@/lib/db/outsideWork';
import { useT } from '@/lib/i18n/context';
import { dateShort, dateOnly } from '@/lib/format';
import type { ActivityEvent, Lot, LotGroup, LotLine, Worker } from '@/lib/types';

export interface Row {
  g: LotGroup;
  x: LotLine;
  label: string;
}

/** Dropdown that fires onPick immediately (mirrors the mobile dropdown). */
export function WorkerSelect({
  hint,
  workers,
  onPick,
  disabled,
}: {
  hint: string;
  workers: Worker[];
  onPick: (id: string) => void;
  disabled?: boolean;
}) {
  const t = useT();
  if (workers.length === 0) {
    return (
      <p className="text-sm font-medium text-danger">
        {t('No workers available for this job. Add one in Workers.')}
      </p>
    );
  }
  return (
    <Select
      aria-label={hint}
      value=""
      disabled={disabled}
      placeholder={hint}
      options={workers.map((w) => ({ value: w.id, label: w.fullName }))}
      onChange={(e) => e.target.value && onPick(e.target.value)}
      className="py-2.5"
    />
  );
}

/** A submitted-but-unapproved line: admin approves or rejects. */
export function PendingBox({
  x,
  busy,
  onApprove,
  onReject,
  submitterName,
}: {
  x: LotLine;
  busy: boolean;
  onApprove: () => void;
  onReject: () => void;
  submitterName?: string;
}) {
  const t = useT();
  const reason = x.pendingReason ? ` · ${x.pendingReason}` : '';
  return (
    <div className="space-y-2">
      <div className="flex items-start gap-2 rounded-md bg-warning/10 p-2.5 text-sm font-semibold text-ink">
        <IconClock size={18} className="mt-0.5 shrink-0 text-warning" />
        <div className="min-w-0 flex-1">
          {submitterName && (
            <div className="text-xs font-bold text-warning-ink">
              {t('Submitted by')} {submitterName}
            </div>
          )}
          {t('Submitted for approval')}: {x.pendingQty} {t('pcs')}
          {reason}
        </div>
        {x.pendingPhoto && (
          <SupaImage bucket={BUCKETS.lot} path={x.pendingPhoto} width={36} height={36} />
        )}
      </div>
      <div className="flex gap-2">
        <Button size="sm" className="flex-1" busy={busy} icon={<IconCheck size={16} />} onClick={onApprove}>
          {t('Approve')}
        </Button>
        <Button size="sm" variant="outline" className="flex-1" disabled={busy} icon={<IconClose size={16} />} onClick={onReject}>
          {t('Reject')}
        </Button>
      </div>
    </div>
  );
}

/** "Pieces received" dialog: qty, reason when it differs, optional work photo. */
export function ReceiveDialog({
  open,
  title,
  max,
  lotId,
  onClose,
  onSubmit,
}: {
  open: boolean;
  title: string;
  max: number;
  lotId: string;
  onClose: () => void;
  onSubmit: (qty: number, reason: string | null, photoPath: string) => Promise<void>;
}) {
  const t = useT();
  const [qty, setQty] = useState(`${max}`);
  const [reason, setReason] = useState('');
  const [photo, setPhoto] = useState<Blob | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) {
      setQty(`${max}`);
      setReason('');
      setPhoto(null);
      setError(null);
      setBusy(false);
    }
  }, [open, max]);

  const q = /^\d+$/.test(qty.trim()) ? parseInt(qty.trim(), 10) : null;
  const differs = q != null && q !== max;

  const submit = async () => {
    if (q == null || q < 0) {
      setError(t('Enter the pieces received'));
      return;
    }
    const r = reason.trim();
    if (q !== max && !r) {
      setError(t(q < max ? 'Please give a reason for the missing pieces' : 'Please give a reason for the extra pieces'));
      return;
    }
    setError(null);
    setBusy(true);
    try {
      let path = '';
      if (photo) path = await uploadFile(BUCKETS.lot, photo, `${lotId}/${newUuid()}.jpg`);
      await onSubmit(q, q !== max ? r : null, path);
    } catch (e: any) {
      // Surface upload/submit failures instead of leaving the dialog spinning.
      setError(e?.message ?? t('Something went wrong'));
    } finally {
      setBusy(false);
    }
  };

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={title}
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
      <div className="space-y-3">
        <Input
          label={`Pieces received (expected ${max})`}
          inputMode="numeric"
          value={qty}
          onChange={(e) => {
            setQty(e.target.value.replace(/\D/g, ''));
            setError(null);
          }}
          error={error}
          autoFocus
        />
        {differs && (
          <Input
            label={t(q < max ? 'Reason for fewer pieces' : 'Reason for extra pieces')}
            value={reason}
            onChange={(e) => {
              setReason(e.target.value);
              setError(null);
            }}
          />
        )}
        <PhotoField label={t('Photo of the work')} onPicked={(b) => setPhoto(b)} />
      </div>
    </Dialog>
  );
}

const emptyShares = () => [
  { key: 0, jobberId: '', pieces: '' },
  { key: 1, jobberId: '', pieces: '' },
];

/** Divides one size between two or more jobbers. */
export function SplitDialog({
  open,
  title,
  total,
  workers,
  onClose,
  onSubmit,
}: {
  open: boolean;
  title: string;
  total: number;
  workers: Worker[];
  onClose: () => void;
  onSubmit: (shares: { jobberId: string; pieces: number }[]) => Promise<void>;
}) {
  const t = useT();
  const [rows, setRows] = useState(emptyShares);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) {
      setRows(emptyShares());
      setBusy(false);
    }
  }, [open]);

  const sum = rows.reduce((a, r) => a + (Number(r.pieces) || 0), 0);
  const remaining = total - sum;
  const picked = rows.map((r) => r.jobberId).filter(Boolean);
  const repeated = new Set(picked).size !== picked.length;
  const valid =
    rows.length >= 2 && picked.length === rows.length && !repeated && rows.every((r) => Number(r.pieces) > 0) && remaining === 0;

  const update = (key: number, patch: { jobberId?: string; pieces?: string }) =>
    setRows((p) => p.map((r) => (r.key === key ? { ...r, ...patch } : r)));

  const submit = async () => {
    setBusy(true);
    try {
      await onSubmit(rows.map((r) => ({ jobberId: r.jobberId, pieces: Number(r.pieces) })));
    } finally {
      setBusy(false);
    }
  };

  return (
    <Dialog
      open={open}
      onClose={busy ? () => {} : onClose}
      title={`${t('Split across jobbers')} · ${title}`}
      size="md"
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
        {rows.map((r) => (
          <div key={r.key} className="flex items-center gap-2">
            <div className="min-w-0 flex-1">
              <Select
                aria-label={t('Jobber')}
                value={r.jobberId}
                placeholder={t('Jobber')}
                options={workers.map((w) => ({ value: w.id, label: w.fullName }))}
                onChange={(e) => update(r.key, { jobberId: e.target.value })}
              />
            </div>
            <div className="w-24 shrink-0">
              <Input
                aria-label={t('Pieces')}
                placeholder={t('Pieces')}
                inputMode="numeric"
                value={r.pieces}
                onChange={(e) => update(r.key, { pieces: e.target.value.replace(/\D/g, '') })}
              />
            </div>
            {rows.length > 2 && (
              <button
                type="button"
                className="shrink-0 rounded-md p-1.5 text-muted hover:bg-surface-2 hover:text-ink"
                aria-label={t('Remove')}
                onClick={() => setRows((p) => p.filter((y) => y.key !== r.key))}
              >
                <IconClose size={16} />
              </button>
            )}
          </div>
        ))}
        <Button
          size="sm"
          variant="outline"
          disabled={rows.length >= workers.length}
          onClick={() => setRows((p) => [...p, { key: p[p.length - 1].key + 1, jobberId: '', pieces: '' }])}
        >
          {t('Add jobber')}
        </Button>
        <p className={`text-sm font-bold ${remaining === 0 ? 'text-success' : 'text-warning'}`}>
          {t('Total')}: {sum} / {total} · {t('Remaining')}: {remaining}
        </p>
        {repeated && <p className="text-sm font-medium text-danger">{t('Choose a different jobber for each share.')}</p>}
      </div>
    </Dialog>
  );
}

const DEPTS = ['cut', 'stitch', 'trim', 'iron'] as const;
const GARMENTS = ['top', 'pant'] as const;
const DEPT_LABEL = { cut: 'Cut', stitch: 'Stitch', trim: 'Trim', iron: 'Iron' } as const;

/** Per-piece rates grid: cut/stitch/trim/iron x top/pant (keys like `cut_top`). */
export function RatesCard({ lot, onSave }: { lot: Lot; onSave: (rates: Record<string, number>) => Promise<void> }) {
  const t = useT();
  const init = () => {
    const m: Record<string, string> = {};
    for (const d of DEPTS)
      for (const g of GARMENTS) {
        const v = lot.rates[`${d}_${g}`];
        m[`${d}_${g}`] = v == null || v === 0 ? '' : `${v}`;
      }
    return m;
  };
  const [vals, setVals] = useState<Record<string, string>>(init);
  const [busy, setBusy] = useState(false);
  // eslint-disable-next-line react-hooks/exhaustive-deps
  useEffect(() => setVals(init()), [lot.id]);

  const save = async () => {
    const rates: Record<string, number> = { ...lot.rates };
    for (const [k, s] of Object.entries(vals)) {
      const v = s.trim();
      if (!v) delete rates[k];
      else {
        const n = Number(v);
        if (Number.isFinite(n)) rates[k] = n;
      }
    }
    setBusy(true);
    try {
      await onSave(rates);
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <div className="grid grid-cols-[64px_1fr_1fr] items-center gap-2 sm:grid-cols-[88px_1fr_1fr]">
        <span />
        <span className="text-center text-sm font-bold text-ink">{t('Top (Rs/pc)')}</span>
        <span className="text-center text-sm font-bold text-ink">{t('Pant (Rs/pc)')}</span>
        {DEPTS.map((d) => (
          <RateRow key={d} d={d} vals={vals} setVals={setVals} onEnter={save} label={t(DEPT_LABEL[d])} />
        ))}
      </div>
      <Button className="mt-4" fullWidth busy={busy} onClick={save}>
        {t('Save rates')}
      </Button>
    </Card>
  );
}

function RateRow({
  d,
  vals,
  setVals,
  onEnter,
  label,
}: {
  d: (typeof DEPTS)[number];
  vals: Record<string, string>;
  setVals: (f: (p: Record<string, string>) => Record<string, string>) => void;
  onEnter: () => void;
  label: string;
}) {
  return (
    <>
      <span className="text-sm text-ink">{label}</span>
      {GARMENTS.map((g) => (
        <Input
          key={g}
          aria-label={`${label} ${g}`}
          inputMode="decimal"
          className="py-2.5 text-center"
          value={vals[`${d}_${g}`]}
          onChange={(e) => {
            const v = e.target.value;
            if (/^\d*\.?\d{0,2}$/.test(v)) setVals((p) => ({ ...p, [`${d}_${g}`]: v }));
          }}
          onKeyDown={(e) => e.key === 'Enter' && onEnter()}
        />
      ))}
    </>
  );
}

export function ActivityList({
  events,
  loading,
  error,
}: {
  events: ActivityEvent[];
  loading: boolean;
  error: string | null;
}) {
  const t = useT();
  if (loading && events.length === 0) return <p className="p-4 text-sm text-muted">…</p>;
  if (error) return <p className="p-4 text-sm text-danger">{error}</p>;
  if (events.length === 0) return <p className="p-4 text-sm text-muted">{t('No activity yet')}</p>;
  return (
    <ul className="max-h-96 divide-y divide-line overflow-y-auto scroll-thin">
      {events.map((e) => (
        <li key={e.id} className="px-4 py-2.5">
          <p className="text-sm font-medium text-ink">{e.event}</p>
          <p className="text-xs text-muted">{dateShort(e.createdAt)}</p>
        </li>
      ))}
    </ul>
  );
}

// ----------------------------------------------------------- outside work
const piecesByColour = (m: Record<string, number>) =>
  Object.entries(m)
    .filter(([, v]) => v > 0)
    .map(([k, v]) => `${k}: ${v}`)
    .join(', ');

/** Outside / handwork job challans for a lot: list + add + receive-back. */
export function OutsideWorkSection({
  lotId,
  colours,
  readOnly,
}: {
  lotId: string;
  colours: string[];
  readOnly: boolean;
}) {
  const t = useT();
  const toast = useToast();
  const [list, setList] = useState<OutsideWork[] | null>(null);
  const [adding, setAdding] = useState(false);
  const [receiving, setReceiving] = useState<OutsideWork | null>(null);

  const reload = () => {
    outsideWorkForLot(lotId)
      .then(setList)
      .catch(() => setList([]));
  };
  useEffect(() => {
    let on = true;
    outsideWorkForLot(lotId)
      .then((r) => {
        if (on) setList(r);
      })
      .catch(() => {
        if (on) setList([]);
      });
    return () => {
      on = false;
    };
  }, [lotId]);

  return (
    <Card className="space-y-3">
      {list == null ? (
        <p className="text-sm text-muted">{t('Loading…')}</p>
      ) : list.length === 0 ? (
        <p className="text-sm text-muted">{t('No outside / handwork sent yet.')}</p>
      ) : (
        <div className="space-y-2">
          {list.map((w) => (
            <div key={w.id} className="rounded-md bg-field p-3">
              <div className="flex items-center justify-between gap-2">
                <span className="font-semibold text-ink">
                  {[w.party, w.workType].filter(Boolean).join('  ·  ') || t('Outside work')}
                </span>
                <StatusPill fg={w.isReceived ? '#059669' : '#B45309'} bg={w.isReceived ? '#D1FAE5' : '#FEF3C7'}>
                  {w.isReceived ? t('Received') : t('Out')}
                </StatusPill>
              </div>
              <p className="mt-1 text-sm text-muted">
                {t('Given')}: {piecesByColour(w.given)} ({w.givenTotal})
              </p>
              {w.isReceived && (
                <p className="text-sm text-success">
                  {t('Received')}: {piecesByColour(w.received)} ({w.receivedTotal})
                </p>
              )}
              <p className="text-sm text-muted">
                {[w.rate != null ? `${t('Rate')}: ₹${w.rate}` : '', w.dateOut ? dateOnly(new Date(w.dateOut)) : '']
                  .filter(Boolean)
                  .join('  ·  ')}
              </p>
              {w.note && <p className="text-sm text-muted">{w.note}</p>}
              {!readOnly && !w.isReceived && (
                <Button size="sm" variant="outline" className="mt-2" onClick={() => setReceiving(w)}>
                  {t('Receive back')}
                </Button>
              )}
            </div>
          ))}
        </div>
      )}
      {!readOnly && (
        <Button variant="outline" fullWidth icon={<IconPlus size={18} />} onClick={() => setAdding(true)}>
          {t('Add outside work')}
        </Button>
      )}
      <OutsideWorkDialog
        open={adding}
        colours={colours}
        onClose={() => setAdding(false)}
        onSubmit={async (draft) => {
          try {
            await createOutsideWork({ lotId, ...draft });
            toast.show(t('Outside work added'));
            setAdding(false);
            reload();
          } catch (e: any) {
            toast.show(e?.message ?? String(e), { error: true });
          }
        }}
      />
      <ReceiveBackDialog
        open={receiving != null}
        colours={colours}
        given={receiving?.given ?? {}}
        onClose={() => setReceiving(null)}
        onSubmit={async (received) => {
          try {
            await receiveOutsideWork(receiving!.id, received);
            toast.show(t('Received'));
            setReceiving(null);
            reload();
          } catch (e: any) {
            toast.show(e?.message ?? String(e), { error: true });
          }
        }}
      />
    </Card>
  );
}

interface OutsideDraft {
  party: string;
  workType: string;
  given: Record<string, number>;
  rate: number | null;
  note: string | null;
  dateOut: string;
}

function OutsideWorkDialog({
  open,
  colours,
  onClose,
  onSubmit,
}: {
  open: boolean;
  colours: string[];
  onClose: () => void;
  onSubmit: (d: OutsideDraft) => Promise<void>;
}) {
  const t = useT();
  const [party, setParty] = useState('');
  const [workType, setWorkType] = useState('');
  const [rate, setRate] = useState('');
  const [note, setNote] = useState('');
  const [date, setDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [qty, setQty] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) {
      setParty('');
      setWorkType('');
      setRate('');
      setNote('');
      setDate(new Date().toISOString().slice(0, 10));
      setQty({});
      setBusy(false);
    }
  }, [open]);

  const given: Record<string, number> = {};
  for (const c of colours) {
    const n = Number(qty[c]) || 0;
    if (n > 0) given[c] = n;
  }
  const total = Object.values(given).reduce((a, b) => a + b, 0);
  const valid = party.trim() !== '' && total > 0;

  const submit = async () => {
    setBusy(true);
    try {
      await onSubmit({
        party: party.trim(),
        workType: workType.trim(),
        given,
        rate: rate.trim() === '' ? null : Number(rate),
        note: note.trim() === '' ? null : note.trim(),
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
      title={t('Add outside work')}
      size="md"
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
        <Input label={t('Jobber / party name')} value={party} onChange={(e) => setParty(e.target.value)} />
        <Input
          label={t('Work type (optional)')}
          placeholder={t('Embroidery, handwork, computer…')}
          value={workType}
          onChange={(e) => setWorkType(e.target.value)}
        />
        <div>
          <p className="mb-1 text-sm font-semibold text-ink">{t('Pieces given, per colour')}</p>
          <div className="space-y-2">
            {colours.map((c) => (
              <div key={c} className="flex items-center gap-2">
                <span className="min-w-0 flex-1 text-sm text-ink">{c}</span>
                <div className="w-28 shrink-0">
                  <Input
                    aria-label={`${c} ${t('Pieces')}`}
                    inputMode="numeric"
                    value={qty[c] ?? ''}
                    onChange={(e) => setQty((p) => ({ ...p, [c]: e.target.value.replace(/\D/g, '') }))}
                  />
                </div>
              </div>
            ))}
          </div>
        </div>
        <div className="flex gap-2">
          <div className="flex-1">
            <Input
              label={t('Rate (optional)')}
              inputMode="decimal"
              value={rate}
              onChange={(e) => setRate(e.target.value.replace(/[^\d.]/g, ''))}
            />
          </div>
          <div className="flex-1">
            <Input type="date" label={t('Date')} value={date} onChange={(e) => setDate(e.target.value)} />
          </div>
        </div>
        <Input label={t('Note (optional)')} value={note} onChange={(e) => setNote(e.target.value)} />
        <p className="text-sm font-semibold text-ink">
          {t('Total')}: {total}
        </p>
      </div>
    </Dialog>
  );
}

function ReceiveBackDialog({
  open,
  colours,
  given,
  onClose,
  onSubmit,
}: {
  open: boolean;
  colours: string[];
  given: Record<string, number>;
  onClose: () => void;
  onSubmit: (received: Record<string, number>) => Promise<void>;
}) {
  const t = useT();
  const [qty, setQty] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) {
      setQty(Object.fromEntries(colours.map((c) => [c, String(given[c] ?? 0)])));
      setBusy(false);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open]);

  const received: Record<string, number> = {};
  for (const c of colours) {
    const n = Number(qty[c]) || 0;
    if (n > 0) received[c] = n;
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
        {colours.map((c) => (
          <div key={c} className="flex items-center gap-2">
            <span className="min-w-0 flex-1 text-sm text-ink">
              {c} ({t('of')} {given[c] ?? 0})
            </span>
            <div className="w-28 shrink-0">
              <Input
                aria-label={c}
                inputMode="numeric"
                value={qty[c] ?? ''}
                onChange={(e) => setQty((p) => ({ ...p, [c]: e.target.value.replace(/\D/g, '') }))}
              />
            </div>
          </div>
        ))}
        <p className="text-sm font-semibold text-ink">
          {t('Total')}: {total}
        </p>
      </div>
    </Dialog>
  );
}
