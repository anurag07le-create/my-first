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
import { IconPlus, IconTrash } from '@/components/icons';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { isAdmin } from '@/lib/types';
import {
  listHandwork,
  createHandwork,
  updateHandworkLegs,
  deleteOutsideWork,
  challanNosByDesign,
  legToDb,
  type OutsideWork,
  type HandworkLeg,
} from '@/lib/db/outsideWork';

const pieces = (m: Record<string, number>) =>
  Object.entries(m)
    .filter(([, v]) => v > 0)
    .map(([k, v]) => `${k}: ${v}`)
    .join(', ');
const today = () => new Date().toISOString().slice(0, 10);

export default function HandworkPage() {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const [list, setList] = useState<OutsideWork[] | null>(null);
  const [challanMap, setChallanMap] = useState<Record<string, string[]>>({});
  const [adding, setAdding] = useState(false);
  const [legFor, setLegFor] = useState<OutsideWork | null>(null); // forward dialog
  const [receiveFor, setReceiveFor] = useState<OutsideWork | null>(null);

  const reload = () => {
    listHandwork().then(setList).catch(() => setList([]));
    challanNosByDesign().then(setChallanMap).catch(() => setChallanMap({}));
  };
  useEffect(() => {
    let on = true;
    listHandwork().then((r) => on && setList(r)).catch(() => on && setList([]));
    challanNosByDesign().then((m) => on && setChallanMap(m)).catch(() => {});
    return () => {
      on = false;
    };
  }, []);

  const save = async (w: OutsideWork, legs: HandworkLeg[], closed?: boolean, msg?: string) => {
    try {
      await updateHandworkLegs(w.id, legs.map(legToDb), closed);
      toast.show(msg ?? t('Saved'));
      reload();
    } catch (e: any) {
      toast.show(e?.message ?? String(e), { error: true });
    }
  };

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

  const complete = (w: OutsideWork) => save(w, w.legs, true, t('Challan completed'));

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
          {list.map((w) => {
            const linked = w.designNo ? challanMap[w.designNo.trim()] ?? [] : [];
            const status = w.isClosed
              ? { label: t('Closed'), fg: '#059669', bg: '#D1FAE5' }
              : w.isOut
                ? { label: `${t('With')} ${w.currentLeg?.jobber ?? ''}`, fg: '#B45309', bg: '#FEF3C7' }
                : { label: `${t('Received from')} ${w.currentLeg?.jobber ?? ''}`, fg: '#4b2fb0', bg: '#EDE9FE' };
            return (
              <Card key={w.id} className="space-y-2">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-bold text-ink">
                    {w.designNo ? `${t('Design')} ${w.designNo}` : t('Handwork')}
                  </span>
                  <div className="flex items-center gap-2">
                    <StatusPill fg={status.fg} bg={status.bg}>{status.label}</StatusPill>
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
                {linked.length > 0 && (
                  <p className="text-[13px] font-semibold text-primary">
                    🔗 {t('Linked to challan')} {linked.join(', ')}
                  </p>
                )}
                <div className="space-y-1">
                  {w.legs.map((leg, i) => (
                    <div key={i} className="rounded-md bg-field px-3 py-2">
                      <div className="text-[13px] font-semibold text-ink">
                        {i + 1}. {leg.jobber}
                        {leg.workType ? `  ·  ${leg.workType}` : ''}
                      </div>
                      <div className="text-xs text-muted">
                        {leg.isReceived
                          ? `${t('sent')} ${leg.givenTotal} → ${t('received')} ${leg.receivedTotal}`
                          : `${t('sent')} ${leg.givenTotal} (${t('out')})`}
                        {leg.rate != null ? `  ·  ${t('Rate')}: ₹${leg.rate}` : ''}
                      </div>
                      <div className="text-xs text-muted">{pieces(leg.given)}</div>
                    </div>
                  ))}
                </div>
                <div className="flex flex-wrap gap-2">
                  {w.isOut && (
                    <Button size="sm" onClick={() => setReceiveFor(w)}>
                      {t('Receive from')} {w.currentLeg?.jobber ?? ''}
                    </Button>
                  )}
                  {w.awaitingNext && (
                    <>
                      <Button size="sm" onClick={() => setLegFor(w)}>
                        {t('Send to next jobber')}
                      </Button>
                      <Button size="sm" variant="outline" onClick={() => complete(w)}>
                        {t('Mark complete')}
                      </Button>
                    </>
                  )}
                </div>
              </Card>
            );
          })}
        </div>
      )}

      {/* create */}
      <LegDialog
        open={adding}
        askDesign
        title={t('New handwork challan')}
        onClose={() => setAdding(false)}
        onSubmit={async (d) => {
          try {
            await createHandwork({
              designNo: d.designNo,
              jobber: d.jobber,
              workType: d.workType,
              given: d.given,
              rate: d.rate,
              dateOut: d.date,
            });
            toast.show(t('Handwork challan created'));
            setAdding(false);
            reload();
          } catch (e: any) {
            toast.show(e?.message ?? String(e), { error: true });
          }
        }}
      />

      {/* forward to next jobber */}
      <LegDialog
        open={legFor != null}
        title={t('Send to next jobber')}
        prefill={legFor?.currentLeg?.received}
        onClose={() => setLegFor(null)}
        onSubmit={async (d) => {
          const w = legFor!;
          const next: HandworkLeg = {
            jobber: d.jobber,
            workType: d.workType,
            given: d.given,
            received: {},
            rate: d.rate,
            dateOut: d.date,
            receivedAt: null,
            givenTotal: 0,
            receivedTotal: 0,
            isReceived: false,
          };
          setLegFor(null);
          await save(w, [...w.legs, next], undefined, t('Sent to the next jobber'));
        }}
      />

      {/* receive current leg */}
      <ReceiveDialog
        open={receiveFor != null}
        given={receiveFor?.currentLeg?.given ?? {}}
        onClose={() => setReceiveFor(null)}
        onSubmit={async (received) => {
          const w = receiveFor!;
          const legs = w.legs.map((l, i) =>
            i === w.legs.length - 1 ? { ...l, received, receivedAt: today(), isReceived: true } : l,
          );
          setReceiveFor(null);
          await save(w, legs, undefined, t('Received'));
        }}
      />
    </div>
  );
}

interface Draft {
  designNo: string;
  jobber: string;
  workType: string;
  given: Record<string, number>;
  rate: number | null;
  date: string;
}

function LegDialog({
  open,
  askDesign = false,
  title,
  prefill,
  onClose,
  onSubmit,
}: {
  open: boolean;
  askDesign?: boolean;
  title: string;
  prefill?: Record<string, number>;
  onClose: () => void;
  onSubmit: (d: Draft) => Promise<void>;
}) {
  const t = useT();
  const [designNo, setDesignNo] = useState('');
  const [jobber, setJobber] = useState('');
  const [workType, setWorkType] = useState('');
  const [rate, setRate] = useState('');
  const [date, setDate] = useState(today);
  const [rows, setRows] = useState<{ colour: string; pcs: string }[]>([{ colour: '', pcs: '' }]);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) {
      setDesignNo('');
      setJobber('');
      setWorkType('');
      setRate('');
      setDate(today());
      const pre = prefill ? Object.entries(prefill).filter(([, v]) => v > 0) : [];
      setRows(pre.length ? pre.map(([c, v]) => ({ colour: c, pcs: String(v) })) : [{ colour: '', pcs: '' }]);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open]);

  const given: Record<string, number> = {};
  for (const r of rows) {
    const c = r.colour.trim();
    const q = parseInt(r.pcs.trim(), 10) || 0;
    if (c && q > 0) given[c] = (given[c] ?? 0) + q;
  }
  const total = Object.values(given).reduce((a, b) => a + b, 0);
  const valid = jobber.trim().length > 0 && total > 0;
  const setRow = (i: number, patch: Partial<{ colour: string; pcs: string }>) =>
    setRows((rs) => rs.map((r, j) => (j === i ? { ...r, ...patch } : r)));

  const submit = async () => {
    setBusy(true);
    try {
      await onSubmit({
        designNo: designNo.trim(),
        jobber: jobber.trim(),
        workType: workType.trim(),
        given,
        rate: rate.trim() ? Number(rate) : null,
        date,
      });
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
          <Button size="sm" busy={busy} disabled={!valid} onClick={submit}>
            {t('Save')}
          </Button>
        </div>
      }
    >
      <div className="space-y-3">
        {askDesign && <Input label={t('Design number')} value={designNo} onChange={(e) => setDesignNo(e.target.value)} />}
        <Input label={t('Jobber / party name')} value={jobber} onChange={(e) => setJobber(e.target.value)} autoFocus />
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
              <Input className="flex-1" placeholder={t('Colour')} value={r.colour} onChange={(e) => setRow(i, { colour: e.target.value })} />
              <Input
                className="w-24"
                inputMode="numeric"
                placeholder={t('Pieces')}
                value={r.pcs}
                onChange={(e) => setRow(i, { pcs: e.target.value.replace(/\D/g, '') })}
              />
            </div>
          ))}
          <Button variant="outline" size="sm" icon={<IconPlus size={16} />} onClick={() => setRows((rs) => [...rs, { colour: '', pcs: '' }])}>
            {t('Add colour')}
          </Button>
        </div>
        <div className="flex gap-2">
          <Input className="flex-1" label={t('Rate (optional)')} inputMode="decimal" value={rate} onChange={(e) => setRate(e.target.value.replace(/[^\d.]/g, ''))} />
          <Input className="flex-1" label={t('Date')} type="date" value={date} onChange={(e) => setDate(e.target.value)} />
        </div>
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
