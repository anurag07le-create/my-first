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

