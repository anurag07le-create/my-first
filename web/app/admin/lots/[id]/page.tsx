'use client';

import Link from 'next/link';
import { useParams, useRouter } from 'next/navigation';
import { useEffect, useMemo, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Card, SectionTitle } from '@/components/ui/Card';
import { ConfirmDialog } from '@/components/ui/Dialog';
import { DataTable, type Column } from '@/components/ui/DataTable';
import { EmptyState } from '@/components/ui/EmptyState';
import { Input } from '@/components/ui/Input';
import { PageHeader } from '@/components/ui/PageHeader';
import { Segmented } from '@/components/ui/Segmented';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { CountBadge, StageChip, StatusPill } from '@/components/ui/Badge';
import { useToast } from '@/components/ui/Toast';
import { SupaImage } from '@/components/SupaImage';
import { IconCheck, IconChevronLeft, IconDownload, IconLock, IconTrash } from '@/components/icons';
import { useLotActivity, useLotLines, useLots, useWorkers, useLotGroups } from '@/lib/hooks/data';
import {
  approvePending,
  assignStitch,
  assignWorker,
  changeJobber,
  changeWorker,
  closeLot,
  deleteLot,
  qcApprove,
  recordReceived,
  rejectPending,
  undoStage,
  saveInvoice,
  setRates,
  setSamplePhoto,
  approveSample,
  rejectSample,
  splitLine,
} from '@/lib/db/lots';
import { BUCKETS } from '@/lib/db/storage';
import { PhotoField } from '@/components/PhotoField';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { lotLabel, dateDMY } from '@/lib/format';
import { Stage } from '@/lib/stages';
import { garmentLabel, lotIsClosed, isAdmin, isSampleApprover, readOnly, roleList, type Lot, type LotGroup, type LotLine, type WorkType } from '@/lib/types';
import { ActivityList, PendingBox, RatesCard, ReceiveDialog, SplitDialog, WorkerSelect, type Row } from './_parts';

type Tab = 'cutting' | 'stitching' | 'qc' | 'trimming' | 'packing';
const TABS: Tab[] = ['cutting', 'stitching', 'qc', 'trimming', 'packing'];
const TAB_LABEL: Record<Tab, string> = {
  cutting: 'Cutting',
  stitching: 'Stitching',
  qc: 'QC',
  trimming: 'Trimming',
  packing: 'Packing',
};
/** Stage a line must be at to show on a tab (stitching shows every stage). */
const TAB_STAGE: Partial<Record<Tab, number>> = { qc: Stage.qc, trimming: Stage.trimming, packing: Stage.ironing };

const photoOf = (x: LotLine): string | null => {
  for (const k of ['5', '4', '2']) {
    const p = x.photos[k];
    if (typeof p === 'string' && p) return p;
  }
  return null;
};

interface ReceiveTarget {
  row: Row;
  title: string;
  max: number;
}

export default function LotDetailPage() {
  const t = useT();
  const toast = useToast();
  const router = useRouter();
  const params = useParams<{ id: string }>();
  const id = params?.id as string;

  const { profile } = useAuth();
  const ro = readOnly(profile);
  const admin = isAdmin(profile);
  const lots = useLots();
  const linesQ = useLotLines(id);
  const groupsQ = useLotGroups(id);
  const activity = useLotActivity(id);
  const workersQ = useWorkers();

  const [tab, setTab] = useState<Tab>('stitching');
  const [garment, setGarment] = useState<'top' | 'pant'>('top');
  const [busyKey, setBusyKey] = useState<string | null>(null);
  const [receive, setReceive] = useState<ReceiveTarget | null>(null);
  const [split, setSplit] = useState<Row | null>(null);
  const [invoice, setInvoice] = useState('');
  const [confirm, setConfirm] = useState<'close' | 'delete' | null>(null);
  const [actBusy, setActBusy] = useState(false);
  const [showActivity, setShowActivity] = useState(false);
  const [pdfBusy, setPdfBusy] = useState<string | null>(null);

  const lot = lots.data.find((l) => l.id === id);
  const lines = useMemo(() => [...linesQ.data].sort((a, b) => a.idx - b.idx), [linesQ.data]);
  const groups = useMemo(() => [...(groupsQ.data ?? [])].sort((a, b) => a.idx - b.idx), [groupsQ.data]);
  const workers = workersQ.data;
  const workerMap = useMemo(() => Object.fromEntries(workers.map((w) => [w.id, w])), [workers]);
  const nameOf = (wid: string | null) => (wid ? workerMap[wid]?.fullName ?? '' : '');

  useEffect(() => {
    setInvoice(lot?.invoiceNo ?? '');
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [lot?.id, lot?.invoiceNo]);

  const workersFor = (wt: WorkType) => workers.filter((w) => w.isActive && w.types.includes(wt));

  const run = async (fn: () => Promise<void>, ok?: string, key?: string): Promise<boolean> => {
    if (key) setBusyKey(key);
    try {
      await fn();
      if (ok) toast.show(ok);
      return true;
    } catch (e: any) {
      toast.show(`${t('Something went wrong')}: ${e?.message ?? e}`, { error: true });
      return false;
    } finally {
      if (key) setBusyKey(null);
    }
  };

  if (lots.loading || (linesQ.loading && lines.length === 0) || (groupsQ.loading && !groupsQ.data)) {
    return <LoadingView />;
  }
  if (lots.error) return <ErrorView message={lots.error} onRetry={lots.reload} />;
  if (linesQ.error) return <ErrorView message={linesQ.error} onRetry={linesQ.reload} />;
  if (!lot) {
    return (
      <>
        <BackHeader title={t('Lot')} />
        <EmptyState title={t('Lot not found')} />
      </>
    );
  }

  const closed = lotIsClosed(lot);
  const label = lotLabel(lot.lotNo);
  const masterName = nameOf(lot.masterId);
  const masterNo = (lot.masterId && workerMap[lot.masterId]?.alterNo) || '';
  const total = lines.reduce((a, x) => a + x.effectiveQty, 0);
  const packed = lines.filter((x) => x.stage === Stage.packed).reduce((a, x) => a + x.currentQty, 0);
  const lineLabel = (g: LotGroup, x: LotLine) => `${g.colour} ${garmentLabel[g.type]} , ${x.size}`;
  const linesOf = (g: LotGroup) => lines.filter((x) => x.groupId === g.id);

  // Top / Bottom tabs: split the per-size lists by garment when the lot has both.
  const garmentTypes = new Set(groups.map((g) => g.type));
  const showGarmentTabs = garmentTypes.size > 1;
  const gSel = showGarmentTabs ? garment : ([...garmentTypes][0] ?? 'top');
  const viewGroups = showGarmentTabs ? groups.filter((g) => g.type === gSel) : groups;

  const pendingCount = (tb: Tab) =>
    tb === 'stitching'
      ? lines.filter((x) => x.stage === Stage.stitching && x.isPending).length
      : tb === 'qc'
        ? lines.filter((x) => x.stage === Stage.qc && x.isPending).length
        : tb === 'trimming'
          ? lines.filter((x) => x.stage === Stage.trimming && x.isPending).length
          : tb === 'packing'
            ? lines.filter((x) => x.stage === Stage.ironing && x.isPending).length
            : 0;

  // Only large lots may split one size across several jobbers.
  const canSplit = lines.reduce((a, x) => a + x.qty, 0) > 400;

  // ---------------------------------------------------------- line actions
  const pendingBox = (r: Row) => {
    const sf = ({ 1: r.x.jobberId, 2: r.x.qcBy, 3: r.x.trimmerId, 4: r.x.packerId } as Record<number, string | null>)[r.x.stage];
    return (
      <PendingBox
        x={r.x}
        submitterName={nameOf(sf ?? null)}
        busy={busyKey === r.x.id}
        onApprove={() => run(() => approvePending(r.x, r.label), t('Submission approved'), r.x.id)}
        onReject={() => run(() => rejectPending(r.x, r.label), t('Submission rejected'), r.x.id)}
      />
    );
  };

  const receiveBtn = (r: Row, text: string, max: number) => (
    <Button size="sm" fullWidth icon={<IconCheck size={16} />} onClick={() => setReceive({ row: r, title: t(text), max })}>
      {t(text)}
    </Button>
  );

  const changeBtn = (r: Row, text: string, fn: () => Promise<void>) => (
    <Button size="sm" variant="outline" fullWidth busy={busyKey === `chg-${r.x.id}`} onClick={() => run(fn, undefined, `chg-${r.x.id}`)}>
      {t(text)}
    </Button>
  );

  const actionsFor = (r: Row): React.ReactNode => {
    if (ro) return null; // read-only viewers get no action controls
    const { x, label: lb } = r;
    if (tab === 'stitching') {
      if (x.stage === Stage.pending) {
        const jobbers = workersFor(r.g.type === 'top' ? 'top' : 'pant');
        return (
          <div className="space-y-2">
            <WorkerSelect
              hint={t('Assign jobber')}
              workers={jobbers}
              disabled={busyKey === x.id}
              onPick={(w) => run(() => assignStitch(x, w, lb), t('Assigned'), x.id)}
            />
            {canSplit && x.qty > 1 && jobbers.length > 1 && (
              <Button size="sm" variant="outline" fullWidth disabled={busyKey === x.id} onClick={() => setSplit(r)}>
                {t('Split across jobbers')}
              </Button>
            )}
          </div>
        );
      }
      if (x.stage === Stage.stitching) {
        if (x.isPending) return pendingBox(r);
        return (
          <div className="space-y-2">
            {receiveBtn(r, 'Stitching done, enter pieces', x.qty)}
            {changeBtn(r, 'Change jobber', () => changeJobber(x, lb))}
          </div>
        );
      }
      return null;
    }
    if (tab === 'qc') {
      // A worker-submitted QC waits for approval; approve/reject clears the
      // pending and advances. Otherwise the admin can QC the line directly.
      if (x.isPending) return pendingBox(r);
      return (
        <Button size="sm" fullWidth busy={busyKey === x.id} onClick={() => run(() => qcApprove(x, lb), t('QC approved'), x.id)}>
          {t('QC approved')}
        </Button>
      );
    }
    const trim = tab === 'trimming';
    const field = trim ? 'trimmer_id' : 'packer_id';
    const owner = trim ? x.trimmerId : x.packerId;
    if (!owner) {
      return (
        <WorkerSelect
          hint={trim ? t('Assign trimmer') : t('Assign packer')}
          workers={workersFor(trim ? 'trim' : 'iron')}
          disabled={busyKey === x.id}
          onPick={(w) => run(() => assignWorker(x, field, w, lb), t('Assigned'), x.id)}
        />
      );
    }
    if (x.isPending) return pendingBox(r);
    return (
      <div className="space-y-2">
        {receiveBtn(r, trim ? 'Trimming done, enter pieces' : 'Ironing done, enter pieces', trim ? x.q2 : x.q3)}
        {changeBtn(r, trim ? 'Change trimmer' : 'Change packer', () => changeWorker(x, field, lb))}
      </div>
    );
  };

  // Admin only: undo a received/completed line (send the pieces back a stage).
  const undoBtn = (r: Row): React.ReactNode => {
    if (!admin || r.x.stage < Stage.qc) return null;
    return (
      <Button
        size="sm"
        variant="outline"
        fullWidth
        className="mt-2"
        busy={busyKey === `undo-${r.x.id}`}
        onClick={() => {
          if (
            typeof window !== 'undefined' &&
            window.confirm(
              t('Undo this step? The pieces go back to the previous department so they can be entered again. This only moves the stage back — it does not change pay.'),
            )
          ) {
            run(() => undoStage(r.x, r.label), t('Sent back a stage'), `undo-${r.x.id}`);
          }
        }}
      >
        {t('Undo (send back a stage)')}
      </Button>
    );
  };

  const piecesFor = (x: LotLine) => (tab === 'stitching' ? x.qty : tab === 'packing' ? x.q3 : x.q2);
  const workerLine = (x: LotLine): string => {
    if (tab === 'trimming') return x.trimmerId ? `${t('Trimmer')}: ${nameOf(x.trimmerId)}` : '';
    if (tab === 'packing') return x.packerId ? `${t('Packer')}: ${nameOf(x.packerId)}` : '';
    return x.jobberId ? `${t('Jobber')}: ${nameOf(x.jobberId)}` : '';
  };

  const columns: Column<Row>[] = [
    { key: 'size', header: t('Size'), render: (r) => <span className="font-semibold">{r.x.size}</span> },
    { key: 'pcs', header: t('Pieces'), render: (r) => `${piecesFor(r.x)} ${t('pcs')}` },
    { key: 'stage', header: t('Stage'), render: (r) => <StageChip stage={r.x.stage} /> },
    { key: 'worker', header: t('Worker'), render: (r) => workerLine(r.x) || '—' },
    {
      key: 'photo',
      header: '',
      render: (r) => {
        const p = photoOf(r.x);
        return p ? <SupaImage bucket={BUCKETS.lot} path={p} width={36} height={36} /> : null;
      },
    },
    { key: 'act', header: t('Action'), className: 'min-w-[260px]', render: (r) => (<>{actionsFor(r)}{undoBtn(r)}</>) },
  ];

  const mobileCard = (r: Row) => {
    const act = actionsFor(r);
    const undo = undoBtn(r);
    const p = photoOf(r.x);
    return (
      <Card key={r.x.id}>
        <div className="flex items-center justify-between gap-2">
          <span className="font-semibold text-ink">
            {r.x.size} · {piecesFor(r.x)} {t('pcs')}
          </span>
          <StageChip stage={r.x.stage} />
        </div>
        {workerLine(r.x) && <p className="mt-1 text-sm text-muted">{workerLine(r.x)}</p>}
        {p && <SupaImage bucket={BUCKETS.lot} path={p} width={44} height={44} className="mt-2" />}
        {(act || undo) && <div className="mt-3">{act}{undo}</div>}
      </Card>
    );
  };

  const stageSections = () => {
    const stg = TAB_STAGE[tab];
    const out: React.ReactNode[] = [];
    for (const g of viewGroups) {
      const gl = linesOf(g).filter((x) => stg == null || x.stage === stg);
      if (gl.length === 0) continue;
      const rows: Row[] = gl.map((x) => ({ g, x, label: lineLabel(g, x) }));
      const pend = tab === 'stitching' ? gl.filter((x) => x.stage === Stage.pending) : [];
      out.push(
        <section key={g.id} className="space-y-2">
          <h3 className="pt-2 font-head text-sm font-bold text-ink">
            {g.colour} {garmentLabel[g.type]}
          </h3>
          {g.type === 'pant' && pend.length > 1 && (
            <div className="max-w-sm">
              <WorkerSelect
                hint={`Assign one jobber to all ${pend.length} pending sizes`}
                workers={workersFor('pant')}
                onPick={(w) =>
                  run(
                    async () => {
                      for (const x of pend) await assignStitch(x, w, lineLabel(g, x));
                    },
                    t('Assigned'),
                  )
                }
              />
            </div>
          )}
          <DataTable columns={columns} rows={rows} keyFn={(r) => r.x.id} mobileCard={mobileCard} />
        </section>,
      );
    }
    if (out.length > 0) return out;
    const empty = {
      stitching: t('Nothing to show'),
      qc: t('No lines waiting for QC'),
      trimming: t('No lines at trimming'),
      packing: t('No lines at packing'),
      cutting: '',
    }[tab];
    return <EmptyState title={empty} />;
  };

  // --------------------------------------------------------------- overview
  const cutting = () =>
    viewGroups.length === 0 ? (
      <EmptyState title={t('No groups in this lot')} />
    ) : (
      <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
        {viewGroups.map((g) => {
          const gl = linesOf(g);
          return (
            <Card key={g.id}>
              <div className="flex items-center justify-between">
                <span className="font-head text-base font-bold text-ink">
                  {g.colour} {garmentLabel[g.type]}
                </span>
                <span className="font-bold text-ink">
                  {gl.reduce((a, x) => a + x.qty, 0)} {t('pcs')}
                </span>
              </div>
              <div className="mt-3 flex flex-wrap gap-2">
                {gl.map((x) => (
                  <span key={x.id} className="rounded-pill bg-field px-3 py-1 text-sm text-ink">
                    {x.size}: {x.qty}
                  </span>
                ))}
              </div>
            </Card>
          );
        })}
      </div>
    );

  const allPacked = lines.length > 0 && lines.every((x) => x.stage === Stage.packed);
  const hasInvoice = (lot.invoiceNo ?? '').trim() !== '';
  const canClose = allPacked && hasInvoice && !closed;
  const remaining = lines.filter((x) => x.stage !== Stage.packed).length;
  const blockers = [
    !allPacked && (lines.length === 0 ? t('The lot has no lines.') : `${remaining} line(s) are not packed yet.`),
    !hasInvoice && t('Save an invoice number first.'),
  ].filter(Boolean) as string[];

  const doPdf = async (kind: 'job' | 'challan' | 'bill') => {
    if (lines.length === 0) {
      toast.show(t('The lot has no lines.'), { error: true });
      return;
    }
    if (kind === 'bill' && !hasInvoice) {
      toast.show(t('Save an invoice number first.'), { error: true });
      return;
    }
    setPdfBusy(kind);
    try {
      const pdf = await import('./_pdf');
      const input = { lot, lines, groups, masterName };
      if (kind === 'job') pdf.jobCardPdf(input);
      else if (kind === 'challan') pdf.challanPdf(input);
      else pdf.billPdf(input);
    } catch (e: any) {
      const what = kind === 'job' ? 'job card' : kind;
      toast.show(`Could not share ${what}: ${e?.message ?? e}`, { error: true });
    } finally {
      setPdfBusy(null);
    }
  };

  const pdfBtn = (kind: 'job' | 'challan' | 'bill', text: string) => (
    <Button variant="outline" fullWidth busy={pdfBusy === kind} icon={<IconDownload size={18} />} onClick={() => doPdf(kind)}>
      {t(text)}
    </Button>
  );

  const overview = (
    <div className="mt-2 grid gap-x-6 lg:grid-cols-2">
      <div>
        {!ro && (
          <>
            <SectionTitle>{t('Rates')}</SectionTitle>
            <RatesCard
              key={`rates-${lot.id}`}
              lot={lot}
              onSave={async (r) => {
                await run(() => setRates(lot.id, r), t('Rates saved'));
              }}
            />
          </>
        )}
        <SectionTitle>{t('Lot slip')}</SectionTitle>
        <Card className="space-y-2">
          {pdfBtn('bill', 'Share bill (PDF)')}
          {pdfBtn('job', 'Share job card (PDF)')}
          {pdfBtn('challan', 'Share challan (PDF)')}
        </Card>
      </div>
      <div>
        {!ro && (<>
        <SectionTitle>{t('Billing & closing')}</SectionTitle>
        <Card className="space-y-3">
          <Input
            label={t('Invoice number')}
            value={invoice}
            onChange={(e) => setInvoice(e.target.value.toUpperCase())}
          />
          <Button
            fullWidth
            busy={busyKey === 'invoice'}
            onClick={() => {
              const v = invoice.trim();
              if (!v) return toast.show(t('Enter an invoice number'), { error: true });
              run(() => saveInvoice(lot.id, v), t('Invoice saved'), 'invoice');
            }}
          >
            {t('Save invoice')}
          </Button>
          {closed ? (
            <p className="font-bold text-success">{t('This lot is closed.')}</p>
          ) : (
            <>
              {!canClose && (
                <p className="text-sm font-medium text-warning">
                  {t('Cannot close yet')}: {blockers.join(' ')}
                </p>
              )}
              <Button fullWidth disabled={!canClose} icon={<IconLock size={18} />} onClick={() => setConfirm('close')}>
                {t('Close lot')}
              </Button>
            </>
          )}
        </Card>
        </>)}
        <SectionTitle>{t('Activity')}</SectionTitle>
        <Card padding="p-0" className="overflow-hidden">
          <button
            className="flex w-full items-center justify-between px-4 py-3 text-left font-semibold text-ink"
            onClick={() => setShowActivity((v) => !v)}
            aria-expanded={showActivity}
          >
            {t('Activity log')}
            <span className="text-muted">{showActivity ? '−' : '+'}</span>
          </button>
          {showActivity && (
            <div className="border-t border-line">
              <ActivityList events={activity.data} loading={activity.loading} error={activity.error} />
            </div>
          )}
        </Card>
        {!ro && (
          <div className="pt-6">
            <Button variant="outline" fullWidth className="!border-danger !text-danger" icon={<IconTrash size={18} />} onClick={() => setConfirm('delete')}>
              {t('Delete lot')}
            </Button>
          </div>
        )}
      </div>
    </div>
  );

  return (
    <div className="pb-10">
      <BackHeader title={`${t('Lot')} ${label}`} />

      {/* header */}
      <Card className="flex flex-col gap-4 sm:flex-row">
        <SupaImage bucket={BUCKETS.lot} path={lot.photoUrl} height={160} className="w-full sm:w-40 sm:shrink-0" />
        <div className="min-w-0 flex-1">
          <div className="flex items-center justify-between gap-2">
            <h2 className="font-head text-xl font-extrabold text-ink">
              {t('Lot')} {label}
            </h2>
            {closed && (
              <StatusPill fg="#059669" bg="#D1FAE5">
                {t('Closed')}
              </StatusPill>
            )}
          </div>
          <div className="mt-2 flex flex-wrap gap-2 text-sm text-ink">
            {lot.challanNo && <Chip>{`${t('Challan')} ${lot.challanNo}`}</Chip>}
            {lot.designNo && <Chip>{`${t('Design')} ${lot.designNo}`}</Chip>}
            {lot.colours.map((c) => (
              <Chip key={c}>{c}</Chip>
            ))}
          </div>
          {masterName && (
            <p className="mt-2 text-sm text-muted">
              {t('Cut by')} {masterName}
              {masterNo ? `  ·  #${masterNo}` : ''}
            </p>
          )}
          <p className="mt-3 text-sm text-ink">
            {packed} {t('of')} {total} {t('pieces packed')}
          </p>
          <div className="mt-1.5 h-2 overflow-hidden rounded-pill bg-field">
            <div
              className="h-full rounded-pill bg-primary transition-all"
              style={{ width: `${total === 0 ? 0 : Math.min(100, (packed / total) * 100)}%` }}
            />
          </div>
        </div>
      </Card>

      {lot.sampleRequired && <SampleCard lot={lot} onChanged={() => lots.reload()} />}

      {/* stage tabs */}
      <div className="scroll-thin -mx-1 mt-4 overflow-x-auto px-1 pb-1">
        <Segmented
          value={tab}
          onChange={(v) => setTab(v as Tab)}
          options={TABS.map((tb) => ({
            value: tb,
            label: (
              <span className="inline-flex items-center gap-1.5">
                {t(TAB_LABEL[tb])}
                <CountBadge count={pendingCount(tb)} />
              </span>
            ),
          }))}
        />
      </div>

      {showGarmentTabs && (
        <div className="mt-3 max-w-xs">
          <Segmented
            value={gSel}
            onChange={(v) => setGarment(v as 'top' | 'pant')}
            options={[
              { value: 'top', label: t('Top') },
              { value: 'pant', label: t('Bottom') },
            ]}
          />
        </div>
      )}

      <div className="mt-3 space-y-3">{tab === 'cutting' ? cutting() : stageSections()}</div>

      {tab === 'cutting' && overview}

      <ReceiveDialog
        open={receive != null}
        title={receive?.title ?? ''}
        max={receive?.max ?? 0}
        lotId={lot.id}
        onClose={() => setReceive(null)}
        onSubmit={async (q, reason, photoPath) => {
          const r = receive!.row;
          const ok = await run(() => recordReceived(r.x, q, reason, r.label, photoPath), t('Submitted for approval'));
          if (ok) setReceive(null);
        }}
      />

      <SplitDialog
        open={split != null}
        title={split?.label ?? ''}
        total={split?.x.qty ?? 0}
        workers={split ? workersFor(split.g.type === 'top' ? 'top' : 'pant') : []}
        onClose={() => setSplit(null)}
        onSubmit={async (shares) => {
          const ok = await run(() => splitLine(split!.x, shares), t('Split done'));
          if (ok) setSplit(null);
        }}
      />

      <ConfirmDialog
        open={confirm === 'close'}
        onClose={() => setConfirm(null)}
        title={`${t('Close lot')} ${label}?`}
        confirmLabel={t('Close lot')}
        busy={actBusy}
        onConfirm={async () => {
          setActBusy(true);
          const ok = await run(() => closeLot(lot.id), t('Lot closed'));
          setActBusy(false);
          if (ok) setConfirm(null);
        }}
      />
      <ConfirmDialog
        open={confirm === 'delete'}
        onClose={() => setConfirm(null)}
        title={`${t('Delete lot')} ${label}?`}
        message={t('This permanently removes the lot, its lines and its history. This cannot be undone.')}
        confirmLabel={t('Delete')}
        danger
        busy={actBusy}
        onConfirm={async () => {
          setActBusy(true);
          try {
            await deleteLot(lot.id);
            router.replace('/admin/lots');
          } catch (e: any) {
            toast.show(`Could not delete: ${e?.message ?? e}`, { error: true });
            setActBusy(false);
            setConfirm(null);
          }
        }}
      />
    </div>
  );
}

function Chip({ children }: { children: React.ReactNode }) {
  return <span className="rounded-pill bg-field px-3 py-1 text-sm font-medium text-ink">{children}</span>;
}

function BackHeader({ title }: { title: string }) {
  return (
    <PageHeader
      title={title}
      back={
        <Link href="/admin/lots" aria-label="Back" className="-ml-1 rounded-md p-1.5 text-muted hover:bg-surface-2 hover:text-ink">
          <IconChevronLeft size={22} />
        </Link>
      }
    />
  );
}

/** Sample-approval card: upload the cutting sample (cutting/admin) and approve
 *  it (sample_approver/admin). The lot can't be stitched until it's approved. */
function SampleCard({ lot, onChanged }: { lot: Lot; onChanged: () => void }) {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const [busy, setBusy] = useState(false);
  const approved = lot.sampleStatus === 'approved';
  const hasPhoto = !!lot.samplePhotoUrl;
  const canUpload = isAdmin(profile) || roleList(profile).includes('cutting');
  const canApprove = isSampleApprover(profile);

  const run = async (fn: () => Promise<void>, ok: string) => {
    setBusy(true);
    try {
      await fn();
      toast.show(ok);
      onChanged();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card className="mt-4">
      <div className="flex items-center justify-between gap-2">
        <h3 className="font-head text-base font-bold text-ink">{t('Sample approval')}</h3>
        <StatusPill fg={approved ? '#059669' : '#B45309'} bg={approved ? '#D1FAE5' : '#FEF3C7'}>
          {approved ? t('Approved') : t('Pending')}
        </StatusPill>
      </div>
      {!approved && <p className="mt-1 text-sm text-muted">{t('This lot cannot enter stitching until the sample is approved.')}</p>}
      {!approved && lot.sampleNote && (
        <p className="mt-1 text-sm font-semibold text-danger">
          {t('Sent back')}: {lot.sampleNote}
        </p>
      )}
      <div className="mt-3 flex flex-col gap-3 sm:flex-row sm:items-start">
        {hasPhoto && <SupaImage bucket={BUCKETS.lot} path={lot.samplePhotoUrl!} width={120} height={120} className="shrink-0" />}
        <div className="min-w-0 flex-1 space-y-2">
          {approved && lot.sampleAt && (
            <p className="text-sm font-semibold text-emerald-600">
              {t('Approved on')} {dateDMY(lot.sampleAt)}
            </p>
          )}
          {canUpload && (
            <PhotoField
              label={hasPhoto ? t('Change sample photo') : t('Upload sample photo')}
              onPicked={(blob) => run(() => setSamplePhoto(lot.id, blob), t('Sample photo uploaded'))}
            />
          )}
          <div className="flex flex-wrap gap-2">
            {canApprove && hasPhoto && !approved && (
              <Button busy={busy} onClick={() => run(() => approveSample(lot.id), t('Sample approved'))}>
                {t('Approve sample')}
              </Button>
            )}
            {canApprove && hasPhoto && !approved && (
              <Button
                variant="outline"
                busy={busy}
                onClick={() => {
                  const n = window.prompt(t('Reason / remarks'));
                  if (n !== null) run(() => rejectSample(lot.id, n.trim()), t('Sample sent back'));
                }}
              >
                {t('Disapprove')}
              </Button>
            )}
            {canApprove && approved && (
              <Button
                variant="outline"
                busy={busy}
                onClick={() => {
                  const n = window.prompt(t('Reason / remarks'));
                  if (n !== null) run(() => rejectSample(lot.id, n.trim()), t('Sample sent back'));
                }}
              >
                {t('Send back')}
              </Button>
            )}
          </div>
          {!hasPhoto && !canUpload && <p className="text-sm text-muted">{t('Waiting for the cutting sample photo.')}</p>}
        </div>
      </div>
    </Card>
  );
}
