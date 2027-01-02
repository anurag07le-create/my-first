'use client';

import { useMemo, useState } from 'react';
import { useParams, useRouter } from 'next/navigation';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Badge } from '@/components/ui/Badge';
import { ConfirmDialog, Dialog } from '@/components/ui/Dialog';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconDownload, IconChevronLeft, IconTrash, IconCheck, IconEdit } from '@/components/icons';
import { SupaImage } from '@/components/SupaImage';
import { useAuth } from '@/components/providers/AuthProvider';
import { canDeleteShop, isAdmin } from '@/lib/types';
import { BUCKETS } from '@/lib/db/storage';
import {
  useFabricTypes,
  useRawChallan,
  useRawChallanLines,
  useRawInward,
  useRawJobbers,
  useRawLots,
  useShopSettings,
} from '@/lib/hooks/data';
import { deleteChallan, updateChallan, updateChallanLines, lotInProduction, type ChallanLineDraft } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { dateDMY, numStr } from '@/lib/format';
import { SIZE_LABELS, fabricCatLabel, cutFor, round2, type FabricCat } from '@/lib/shopTypes';
import { printChallan } from './_challanPrint';
import { ReceiveDialog } from './ReceiveDialog';
import { SendToFactoryDialog } from './SendToFactoryDialog';

export default function ChallanDetailPage() {
  const t = useT();
  const toast = useToast();
  const router = useRouter();
  const params = useParams();
  const id = `${params?.id ?? ''}`;

  const chH = useRawChallan();
  const lineH = useRawChallanLines();
  const jobH = useRawJobbers();
  const inwH = useRawInward();
  const lotsH = useRawLots();
  const fabH = useFabricTypes();
  const { data: settings } = useShopSettings();

  const { profile } = useAuth();
  const admin = isAdmin(profile);
  const canDelete = canDeleteShop(profile);
  const [receiving, setReceiving] = useState(false);
  const [sending, setSending] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [busy, setBusy] = useState(false);
  const [editing, setEditing] = useState(false);
  const [ef, setEf] = useState({ challanNo: '', designNo: '', chDate: '', returnDate: '', jobberId: '', lengthInch: '', astar: '' });
  type EditLine = { lotId: string; cat: FabricCat; use: string; per: string };
  const [elines, setElines] = useState<EditLine[]>([]);
  const [lockNote, setLockNote] = useState<string | null>(null);
  const [checking, setChecking] = useState(false);
  const ymd = (d: Date | null) => (d ? d.toISOString().slice(0, 10) : '');

  const challan = chH.data.find((c) => c.id === id) ?? null;
  const lines = useMemo(() => lineH.data.filter((l) => l.challanId === id), [lineH.data, id]);
  const lotsById = useMemo(() => Object.fromEntries(lotsH.data.map((l) => [l.id, l])), [lotsH.data]);
  const jobber = challan?.jobberId ? jobH.data.find((j) => j.id === challan.jobberId) ?? null : null;

  const firstLot = lines[0]?.rawLotId ? lotsById[lines[0].rawLotId] : null;
  const firstInward = firstLot ? inwH.data.find((i) => i.id === firstLot.inwardId) ?? null : null;
  const fabricName = firstInward?.fabricTypeId ? fabH.data.find((f) => f.id === firstInward.fabricTypeId)?.name ?? '' : '';

  const loading = chH.loading || lineH.loading;
  if (loading && !challan) return <LoadingView />;
  if (!challan) {
    return (
      <div className="pb-10">
        <PageHeader title={t('Challan')} back={<BackButton />} />
        <Card><p className="text-muted">{t('Challan not found.')}</p></Card>
      </div>
    );
  }

  const totalPcs = lines.reduce((a, l) => a + l.pieces, 0);
  const received = challan.recvDate != null;
  // A "pending" challan has no assignment yet (not a factory lot, not a legacy
  // outside-jobber challan) — it can be sent to the factory.
  const isPending = challan.jobType !== 'factory' && challan.jobType !== 'outside' && !challan.lotId;
  const notSent = isPending && !challan.closed;

  const doPrint = () =>
    printChallan({ settings, challan, jobber, lines, firstInward, fabricName, lotsById });

  const doDelete = async () => {
    setBusy(true);
    try {
      await deleteChallan(challan.id);
      toast.show(t('Challan deleted'));
      router.replace('/shop/challan');
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
      setBusy(false);
      setDeleting(false);
    }
  };

  // ---- cloth-line editing (lot + metres per colour line) ----
  const fabById = Object.fromEntries(fabH.data.map((f) => [f.id, f]));
  const inwById = Object.fromEntries(inwH.data.map((i) => [i.id, i]));
  const lotCat = (lotId: string, fallback: FabricCat): FabricCat => {
    const inw = inwById[lotsById[lotId]?.inwardId ?? ''];
    return (inw?.fabricTypeId && fabById[inw.fabricTypeId]?.cat) || fallback;
  };
  // Balance per lot with THIS challan's own usage added back.
  const baseBal: Record<string, number> = {};
  for (const l of lotsH.data) baseBal[l.id] = l.metres;
  for (const l of lineH.data) if (l.rawLotId && l.challanId !== challan.id) baseBal[l.rawLotId] = (baseBal[l.rawLotId] ?? 0) - l.metresUsed;
  const lotLabel = (lotId: string) => {
    const lot = lotsById[lotId];
    const inw = lot ? inwById[lot.inwardId] : null;
    const fab = inw?.fabricTypeId ? fabById[inw.fabricTypeId] : null;
    return `${lot?.colour || t('Colour')} · ${fab?.name ?? ''} · ${inw?.partyBillNo ?? '–'} · ${numStr(round2(baseBal[lotId] ?? 0))} m`;
  };
  // Sequential plans so two lines on one lot can't overdraw it.
  const remaining: Record<string, number> = { ...baseBal };
  const plans = elines.map((el) => {
    const per = parseFloat(el.per);
    const useV = parseFloat(el.use);
    const avail = el.lotId ? round2(remaining[el.lotId] ?? 0) : 0;
    const c = cutFor(avail, per > 0 ? per : 0, useV > 0 ? useV : null);
    if (el.lotId) remaining[el.lotId] = avail - c.used;
    return { per, c };
  });
  const editTotal = plans.reduce((a, p) => a + p.c.total, 0);
  const setLine = (i: number, patch: Partial<EditLine>) =>
    setElines((s) => s.map((x, j) => (j === i ? { ...x, ...patch } : x)));
  const decimal = (raw: string) => /^\d*\.?\d{0,2}$/.test(raw);

  const openEdit = () => {
    setElines(lines.map((l) => ({ lotId: l.rawLotId ?? '', cat: l.cat, use: String(l.metresUsed), per: l.metresPerPiece > 0 ? String(l.metresPerPiece) : '' })));
    if (challan.jobType === 'factory' && challan.lotId) {
      setLockNote(null);
      setChecking(true);
      lotInProduction(challan.lotId)
        .then((p) => setLockNote(p ? t("Lot already in production — cloth can't be changed.") : null))
        .catch(() => setLockNote(t("Couldn't verify the lot status — cloth can't be changed.")))
        .finally(() => setChecking(false));
    } else if (challan.jobType !== 'factory' && received) {
      setLockNote(t("Goods already received — cloth can't be changed."));
    } else {
      setLockNote(null);
    }
    setEf({
      challanNo: challan.challanNo,
      designNo: challan.designNo,
      chDate: ymd(challan.chDate) || ymd(new Date()),
      returnDate: ymd(challan.returnDate),
      jobberId: challan.jobberId ?? '',
      lengthInch: challan.lengthInch != null ? String(challan.lengthInch) : '',
      astar: challan.astar,
    });
    setEditing(true);
  };
  const saveEdit = async () => {
    const editCloth = !lockNote && !checking;
    let drafts: ChallanLineDraft[] = [];
    if (editCloth) {
      for (let i = 0; i < elines.length; i++) {
        if (!elines[i].lotId || !(plans[i].per > 0) || plans[i].c.total < 1) {
          toast.show(t('Pick a lot with enough cloth for at least one piece.'), { error: true });
          return;
        }
      }
      drafts = elines.map((el, i) => ({
        rawLotId: el.lotId,
        colour: lotsById[el.lotId]?.colour ?? '',
        cat: el.cat,
        metresUsed: plans[i].c.used,
        metresPerPiece: plans[i].per,
        sizes: plans[i].c.sizes,
        pieces: plans[i].c.total,
        leftM: plans[i].c.left,
      }));
    }
    setBusy(true);
    try {
      await updateChallan(challan.id, {
        challanNo: ef.challanNo,
        designNo: ef.designNo,
        chDate: ef.chDate,
        returnDate: ef.returnDate || null,
        jobberId: ef.jobberId || null,
        lengthInch: ef.lengthInch.trim() ? parseFloat(ef.lengthInch) : null,
        astar: ef.astar,
      });
      if (editCloth && drafts.length) await updateChallanLines(challan.id, drafts);
      toast.show(t('Challan updated'));
      setEditing(false);
      chH.reload();
      lineH.reload();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="pb-10">
      <PageHeader
        title={`${t('Ch')}. ${challan.challanNo}`}
        subtitle={`${t('Design')} ${challan.designNo} · ${dateDMY(challan.chDate)}`}
        back={<BackButton />}
        actions={
          <>
            <Button variant="outline" icon={<IconDownload size={18} />} onClick={doPrint}>
              {t('Print challan')}
            </Button>
            {challan.jobType === 'outside' && !received && (
              <Button icon={<IconCheck size={18} />} onClick={() => setReceiving(true)}>
                {t('Receive goods')}
              </Button>
            )}
            {admin && notSent && (
              <Button icon={<IconCheck size={18} />} onClick={() => setSending(true)}>
                {t('Send to factory')}
              </Button>
            )}
            {admin && (
              <Button variant="outline" icon={<IconEdit size={18} />} onClick={openEdit}>
                {t('Edit')}
              </Button>
            )}
          </>
        }
      />

      <div className="mb-5 flex flex-wrap items-center gap-2">
        <Badge tone={challan.jobType === 'factory' ? 'info' : isPending ? 'warning' : 'accent'}>
          {challan.jobType === 'factory' ? t('Factory') : isPending ? t('Add-on task') : t('Outside job')}
        </Badge>
        {challan.factoryLotNo != null && <Badge tone="neutral">FL-{challan.factoryLotNo}</Badge>}
        {notSent && <Badge tone="warning">{t('Not sent to factory yet')}</Badge>}
        {challan.jobType === 'factory' && challan.lotId && (
          challan.closed ? (
            <Badge tone="success">{t('Lot completed')}</Badge>
          ) : (
            <Badge tone="info">{t('Open — lot in progress')}</Badge>
          )
        )}
        {received && (
          <Badge tone={challan.closed ? 'success' : 'neutral'}>
            {t('Received')} · {dateDMY(challan.recvDate)}
            {challan.closed ? '' : ` · ${t('partial')}`}
          </Badge>
        )}
        {!challan.closed && !received && challan.jobType === 'outside' && <Badge tone="neutral">{t('Open')}</Badge>}
        {jobber && <span className="text-sm text-muted">{jobber.name}</span>}
      </div>

      <div className="mb-5 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        <Info label={t('Cutting type')} value={challan.cuttingType || '—'} />
        <Info label={t('Top cut')} value={challan.topCut != null ? `${numStr(challan.topCut)} m/pc` : '—'} />
        <Info label={t('Bottom cut')} value={challan.bottomCut != null ? `${numStr(challan.bottomCut)} m/pc` : '—'} />
        <Info label={t('Astar')} value={challan.astar || '—'} />
        <Info label={t('Length (inch)')} value={challan.lengthInch != null ? numStr(challan.lengthInch) : '—'} />
        <Info label={t('Return date')} value={dateDMY(challan.returnDate) || '—'} />
        <Info label={t('Total pcs')} value={`${totalPcs}`} />
      </div>

      <SectionTitle>{t('Lines')}</SectionTitle>
      <Card className="overflow-x-auto" padding="p-0">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-line text-left text-xs text-muted">
              <th className="p-3">{t('Colour')}</th>
              <th className="p-3">{t('Category')}</th>
              {SIZE_LABELS.map((s) => (
                <th key={s} className="p-3 text-right">{s}</th>
              ))}
              <th className="p-3 text-right">{t('Pcs')}</th>
              <th className="p-3 text-right">{t('Used')}</th>
              {received && <th className="p-3 text-right">{t('Received')}</th>}
            </tr>
          </thead>
          <tbody>
            {lines.map((l) => (
              <tr key={l.id} className="border-b border-line last:border-0">
                <td className="p-3 font-semibold text-ink">{l.colour}</td>
                <td className="p-3 text-muted">{t(fabricCatLabel[l.cat])}</td>
                {l.sizes.map((s, i) => (
                  <td key={i} className="p-3 text-right text-ink-2">{s}</td>
                ))}
                <td className="p-3 text-right font-bold text-primary">{l.pieces}</td>
                <td className="p-3 text-right text-ink-2">{numStr(l.metresUsed)} m</td>
                {received && (
                  <td className="p-3 text-right text-ink-2">
                    {l.recvSizes ? l.recvSizes.reduce((a, b) => a + b, 0) : '—'}
                  </td>
                )}
              </tr>
            ))}
          </tbody>
        </table>
      </Card>

      {challan.recvNote && (
        <p className="mt-3 text-sm text-muted">
          {t('Receive note')}: {challan.recvNote}
        </p>
      )}

      {challan.photoUrl && (
        <div className="mt-6">
          <SectionTitle>{t('Photo')}</SectionTitle>
          <Card>
            <SupaImage bucket={BUCKETS.lot} path={challan.photoUrl} className="max-h-80 w-auto" fit="contain" />
          </Card>
        </div>
      )}

      {canDelete && (challan.jobType === 'outside' || isPending) && (
        <div className="mt-6">
          <Button variant="ghost" size="sm" icon={<IconTrash size={16} />} className="text-danger" onClick={() => setDeleting(true)}>
            {t('Delete challan')}
          </Button>
        </div>
      )}

      <Dialog
        open={editing}
        onClose={busy ? () => {} : () => setEditing(false)}
        title={t('Edit challan')}
        size="xl"
        footer={
          <div className="flex justify-end gap-2">
            <Button variant="outline" onClick={() => setEditing(false)} disabled={busy}>
              {t('Cancel')}
            </Button>
            <Button onClick={saveEdit} busy={busy}>
              {t('Save')}
            </Button>
          </div>
        }
      >
        <div className="space-y-4">
          <div className="grid gap-4 sm:grid-cols-2">
            <Input label={t('Challan number')} value={ef.challanNo} onChange={(e) => setEf({ ...ef, challanNo: e.target.value })} />
            <Input label={t('Design number')} value={ef.designNo} onChange={(e) => setEf({ ...ef, designNo: e.target.value })} />
            <Input label={t('Date')} type="date" value={ef.chDate} onChange={(e) => setEf({ ...ef, chDate: e.target.value })} />
            <Input label={t('Return date')} type="date" value={ef.returnDate} onChange={(e) => setEf({ ...ef, returnDate: e.target.value })} />
          </div>
          <Select
            label={challan.jobType === 'factory' ? t('Cutting master') : t("Jobber's name")}
            value={ef.jobberId}
            onChange={(e) => setEf({ ...ef, jobberId: e.target.value })}
            placeholder={t('Select name')}
            options={jobH.data.map((j) => ({ value: j.id, label: j.name }))}
          />
          <div className="grid gap-4 sm:grid-cols-2">
            <Input label={t('Length in inches (optional)')} value={ef.lengthInch} onChange={(e) => setEf({ ...ef, lengthInch: e.target.value })} />
            <Input label={t('Astar (optional)')} value={ef.astar} onChange={(e) => setEf({ ...ef, astar: e.target.value })} />
          </div>

          <div className="border-t border-line pt-4">
            <h4 className="mb-2 font-head text-sm font-bold text-ink">{t('Cloth')}</h4>
            {checking ? (
              <p className="text-sm text-muted">{t('Checking…')}</p>
            ) : lockNote ? (
              <p className="text-sm text-muted">{lockNote}</p>
            ) : (
              <div className="space-y-3">
                {elines.map((el, i) => {
                  const p = plans[i];
                  const opts = lotsH.data
                    .filter((l) => lotCat(l.id, el.cat) === el.cat && ((baseBal[l.id] ?? 0) > 0.0001 || l.id === el.lotId))
                    .map((l) => ({ value: l.id, label: lotLabel(l.id) }));
                  return (
                    <div key={i} className="rounded-lg border border-line bg-surface-2 p-3">
                      <div className="mb-2 text-sm font-semibold text-ink">{t(fabricCatLabel[el.cat])}</div>
                      <Select
                        label={t('Lot')}
                        value={el.lotId}
                        onChange={(e) => setLine(i, { lotId: e.target.value, use: '' })}
                        placeholder={t('Select lot')}
                        options={opts}
                      />
                      <div className="mt-2 grid gap-3 sm:grid-cols-2">
                        <Input
                          label={t('Metres to use (optional)')}
                          placeholder={t('whole lot')}
                          inputMode="decimal"
                          value={el.use}
                          onChange={(e) => decimal(e.target.value) && setLine(i, { use: e.target.value })}
                        />
                        <Input
                          label={t('Cut (m/pc)')}
                          inputMode="decimal"
                          value={el.per}
                          onChange={(e) => decimal(e.target.value) && setLine(i, { per: e.target.value })}
                        />
                      </div>
                      <div className="mt-2 text-sm">
                        {!el.lotId ? (
                          <p className="text-danger">{t('Pick a lot.')}</p>
                        ) : !(p.per > 0) ? (
                          <p className="text-muted">{t('Enter the metres per piece.')}</p>
                        ) : p.c.total < 1 ? (
                          <p className="text-warning">{t('No full piece at this cut.')}</p>
                        ) : (
                          <>
                            <p className="font-semibold text-ink">
                              {SIZE_LABELS.map((s, k) => `${s} ${p.c.sizes[k]}`).join(' · ')} = <span className="text-primary">{p.c.total}</span> {t('pcs')}
                            </p>
                            <p className="text-muted">
                              {numStr(p.c.used)} m {t('used')} · {numStr(p.c.left)} m {t('left')}
                            </p>
                          </>
                        )}
                      </div>
                    </div>
                  );
                })}
                <p className="text-right text-sm text-muted">
                  {t('Total pcs')}: <span className="font-bold text-ink">{editTotal}</span>
                </p>
              </div>
            )}
          </div>
        </div>
      </Dialog>

      <ReceiveDialog
        open={receiving}
        onClose={() => setReceiving(false)}
        challan={challan}
        lines={lines}
        onSaved={() => setReceiving(false)}
      />

      {admin && (
        <SendToFactoryDialog
          open={sending}
          onClose={() => setSending(false)}
          challan={challan}
          lines={lines}
          onSaved={() => {
            setSending(false);
            chH.reload();
          }}
        />
      )}

      <ConfirmDialog
        open={deleting}
        onClose={() => setDeleting(false)}
        onConfirm={doDelete}
        title={t('Delete challan')}
        message={t('Delete this challan? You can restore it for 7 days.')}
        confirmLabel={t('Delete')}
        danger
        busy={busy}
      />
    </div>
  );
}

function BackButton() {
  const router = useRouter();
  const t = useT();
  return (
    <button
      onClick={() => router.push('/shop/challan')}
      aria-label={t('Back')}
      className="inline-flex h-10 w-10 items-center justify-center rounded-md text-ink-2 transition hover:bg-surface-2 hover:text-ink"
    >
      <IconChevronLeft size={20} />
    </button>
  );
}

function Info({ label, value }: { label: string; value: string }) {
  return (
    <div className="rounded-lg border border-line bg-surface p-3">
      <div className="overline">{label}</div>
      <div className="mt-1 font-head text-base font-bold text-ink">{value}</div>
    </div>
  );
}
