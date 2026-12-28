'use client';

import { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { useLots, useWorkers, useWorkerMap } from '@/lib/hooks/data';
import { useRealtimeList } from '@/lib/hooks/useRealtime';
import {
  parseLotGroup,
  parseLotLine,
  appRoleLabel,
  lotIsClosed,
  garmentLabel,
  jobberStage,
  inchargeStage,
  isJobberRole,
  isInchargeRole,
} from '@/lib/types';
import type { AppRole, Lot, LotGroup, LotLine, WorkType } from '@/lib/types';
import { lotLabel, dateOnly } from '@/lib/format';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingView, ErrorView } from '@/components/ui/Spinner';
import { Segmented } from '@/components/ui/Segmented';
import { Select } from '@/components/ui/Select';
import { IconCheck, IconClock, IconShirt, IconPlus, IconClose, IconEye, IconPerson } from '@/components/icons';
import { Button } from '@/components/ui/Button';
import { useToast } from '@/components/ui/Toast';
import { SupaImage } from '@/components/SupaImage';
import { BUCKETS } from '@/lib/db/storage';
import {
  ensureMyWorker,
  qcApprove,
  assignStitch,
  assignWorker,
  approvePending,
  rejectPending,
  changeJobber,
  changeWorker,
  managerReceive,
  recordReceived,
} from '@/lib/db/lots';
import { piecesAt } from './_lib';
import { ReceiveDialog } from './_ReceiveDialog';

interface Job {
  lot: Lot;
  line: LotLine;
  group?: LotGroup;
  label: string;
}

interface TabDef {
  key: string;
  label: string;
  body: React.ReactNode;
}

/** The worker a line is currently assigned to, at its jobber stage (null if
 *  unassigned) — stitching uses jobberId, trimming trimmerId, packing packerId. */
function assigneeAt(x: LotLine): string | null {
  if (x.stage === 1) return x.jobberId ?? null;
  if (x.stage === 3) return x.trimmerId ?? null;
  if (x.stage === 4) return x.packerId ?? null;
  return null;
}

export default function WorkerHomePage() {
  const t = useT();
  const { profile } = useAuth();
  const roles: AppRole[] = useMemo(
    () => (profile ? (profile.roles.length ? profile.roles : profile.role ? [profile.role] : []) : []),
    [profile],
  );
  const lots = useLots();
  const lines = useRealtimeList<LotLine>({
    table: 'lot_lines',
    parse: parseLotLine,
    order: { column: 'idx', ascending: true },
  });
  const groups = useRealtimeList<LotGroup>({ table: 'lot_groups', parse: parseLotGroup });
  const [active, setActive] = useState('');
  // This worker's id, so a jobber sees only the lines assigned to them.
  const [myId, setMyId] = useState<string | null>(null);
  useEffect(() => {
    let on = true;
    ensureMyWorker()
      .then((id) => { if (on) setMyId(id); })
      .catch(() => {});
    return () => { on = false; };
  }, []);

  const collect = useMemo(() => {
    const lotMap = new Map(lots.data.map((l) => [l.id, l]));
    const gm = new Map(groups.data.map((g) => [g.id, g]));
    return (stages: number[]): Job[] => {
      const out: Job[] = [];
      for (const x of lines.data) {
        if (!stages.includes(x.stage)) continue;
        const lot = lotMap.get(x.lotId);
        if (!lot || lotIsClosed(lot)) continue;
        const g = gm.get(x.groupId);
        const what = g ? ` · ${g.colour} ${t(garmentLabel[g.type])}` : '';
        out.push({ lot, line: x, group: g, label: `${t('Lot')} ${lotLabel(lot.lotNo)}${what} · ${x.size}` });
      }
      out.sort((a, b) => b.lot.lotNo - a.lot.lotNo || a.line.idx - b.line.idx);
      return out;
    };
  }, [lots.data, lines.data, groups.data, t]);

  if (lots.loading || lines.loading || groups.loading) return <LoadingView />;
  if (lots.error) return <ErrorView message={lots.error} onRetry={lots.reload} />;
  if (lines.error) return <ErrorView message={lines.error} onRetry={lines.reload} />;

  const reload = () => lines.reload();
  const tabs: TabDef[] = [];
  for (const r of roles.filter(isJobberRole)) {
    // Packing is a shared pool — every packing worker sees the whole lot and
    // self-submits. Other jobber stages show only this worker's assigned lines.
    const body =
      r === 'packing' ? (
        <PackingPool jobs={collect([4])} reload={reload} />
      ) : (
        <JobberList
          jobs={myId ? collect([jobberStage(r)!]).filter((j) => assigneeAt(j.line) === myId) : []}
          reload={reload}
        />
      );
    tabs.push({ key: `j-${r}`, label: t(appRoleLabel[r]), body });
  }
  if (roles.includes('qc')) {
    tabs.push({ key: 'qc', label: t('QC'), body: <QcList jobs={collect([2])} reload={reload} /> });
  }
  for (const r of roles.filter(isInchargeRole)) {
    const stages = r === 'stitch_incharge' ? [0, 1] : [inchargeStage(r)!];
    tabs.push({
      key: `i-${r}`,
      label: t(appRoleLabel[r]),
      body: <InchargeView role={r} jobs={collect(stages)} reload={reload} />,
    });
  }
  if (roles.includes('cutting')) {
    tabs.push({ key: 'new', label: t('New lot'), body: <CreateLotView lots={lots.data} /> });
  }

  const subtitle = [roles.map((r) => t(appRoleLabel[r])).join(' · '), profile?.fullName ?? '']
    .filter(Boolean)
    .join(' · ');
  const current = tabs.find((x) => x.key === active) ?? tabs[0];

  return (
    <div className="mx-auto w-full max-w-3xl">
      <PageHeader title={t('My work')} subtitle={subtitle} />
      {tabs.length === 0 ? (
        <EmptyState icon={<IconCheck size={48} />} title={t('Nothing waiting')} />
      ) : (
        <>
          {tabs.length > 1 && (
            <div className="mb-4 overflow-x-auto pb-1">
              <Segmented
                value={current.key}
                onChange={setActive}
                options={tabs.map((x) => ({ value: x.key, label: x.label }))}
              />
            </div>
          )}
          {current.body}
        </>
      )}
    </div>
  );
}

function LotPhoto({ lot, className }: { lot: Lot; className: string }) {
  if (!lot.photoUrl) return null;
  return <SupaImage bucket={BUCKETS.lot} path={lot.photoUrl} rounded="rounded-md" fit="cover" className={className} />;
}

function Pieces({ n }: { n: number }) {
  const t = useT();
  return (
    <div className="num text-3xl font-extrabold text-ink">
      {n} <span className="text-base font-bold text-muted">{t('pieces')}</span>
    </div>
  );
}

function Nothing() {
  const t = useT();
  return <EmptyState icon={<IconCheck size={48} />} title={t('Nothing waiting')} />;
}

// ----------------------------------------------------------------- jobber tab
// Workers are VIEW-ONLY: they see their assigned work but do not submit pieces.
// Their manager records the finished pieces on their behalf (managerReceive).
function JobberList({ jobs }: { jobs: Job[]; reload: () => void }) {
  if (jobs.length === 0) return <Nothing />;
  return (
    <div className="grid gap-3 md:grid-cols-2">
      {jobs.map((j) => (
        <JobCard key={j.line.id} job={j} />
      ))}
    </div>
  );
}

function JobCard({ job }: { job: Job }) {
  const t = useT();
  return (
    <Card className="flex flex-col gap-3 p-4">
      <LotPhoto lot={job.lot} className="h-32 w-full" />
      <div className="font-head text-base font-bold text-ink">{job.label}</div>
      <Pieces n={piecesAt(job.line)} />
      {job.line.isPending ? (
        <div className="flex items-center justify-center gap-2 rounded-md bg-warning-soft px-3 py-3.5 text-center text-sm font-bold text-warning-ink">
          <IconClock size={18} />
          <span>{t('Submitted — waiting for approval')}</span>
        </div>
      ) : (
        <div className="flex items-center gap-2 rounded-md bg-primary/10 px-3 py-3 text-sm font-semibold text-primary">
          <IconEye size={18} className="shrink-0" />
          <span>{t('Your manager records this when done')}</span>
        </div>
      )}
    </Card>
  );
}

// ------------------------------------------------------------- packing pool
/** Shared packing: every packing worker sees the whole lot (all colours/sizes
 *  at packing), split into Top / Bottom tabs. Any of them enters the pieces they
 *  packed for a size and submits for approval — credited to them. A size already
 *  submitted is locked until a manager approves it. */
function PackingPool({ jobs, reload }: { jobs: Job[]; reload: () => void }) {
  const t = useT();
  const [garment, setGarment] = useState<'top' | 'pant'>('top');
  const [receiving, setReceiving] = useState<Job | null>(null);
  if (jobs.length === 0) return <Nothing />;

  const types = new Set(jobs.map((j) => j.group?.type).filter(Boolean) as ('top' | 'pant')[]);
  const showTabs = types.size > 1;
  const sel = showTabs ? garment : ([...types][0] ?? 'top');
  const shown = showTabs ? jobs.filter((j) => j.group?.type === sel) : jobs;

  const order: Lot[] = [];
  const byLot = new Map<string, Job[]>();
  for (const j of shown) {
    if (!byLot.has(j.lot.id)) {
      byLot.set(j.lot.id, []);
      order.push(j.lot);
    }
    byLot.get(j.lot.id)!.push(j);
  }

  return (
    <>
      {showTabs && (
        <div className="mb-4 max-w-xs">
          <Segmented
            value={sel}
            onChange={(v) => setGarment(v as 'top' | 'pant')}
            options={[
              { value: 'top', label: t('Top') },
              { value: 'pant', label: t('Bottom') },
            ]}
          />
        </div>
      )}
      <div className="flex flex-col gap-7">
        {order.map((lot) => (
          <div key={lot.id} className="flex flex-col gap-2.5">
            <LotHeaderCard lot={lot} />
            <div className="grid gap-3 md:grid-cols-2">
              {byLot.get(lot.id)!.map((j) => (
                <PackingCard key={j.line.id} job={j} onReceive={() => setReceiving(j)} />
              ))}
            </div>
          </div>
        ))}
      </div>
      <ReceiveDialog
        job={receiving}
        max={receiving ? piecesAt(receiving.line) : 0}
        onClose={() => setReceiving(null)}
        onDone={reload}
        savedMessage="Submitted for approval"
        onSave={
          receiving
            ? async (qty, reason) => {
                const wid = await ensureMyWorker();
                await recordReceived(receiving.line, qty, reason, receiving.label, '', wid);
              }
            : undefined
        }
      />
    </>
  );
}

function PackingCard({ job, onReceive }: { job: Job; onReceive: () => void }) {
  const t = useT();
  const names = useWorkerMap();
  const x = job.line;
  const who = x.isPending ? (x.packerId && names[x.packerId]?.fullName) || '' : '';
  return (
    <Card className="flex flex-col gap-3 p-4">
      <div className="font-head text-base font-bold text-ink">{job.label}</div>
      <Pieces n={piecesAt(x)} />
      {x.isPending ? (
        <div className="flex flex-col items-center gap-1 rounded-md bg-warning-soft px-3 py-3 text-center text-sm font-bold text-warning-ink">
          {who && (
            <span className="text-xs">
              {t('Packed by')} {who}
            </span>
          )}
          <span className="inline-flex items-center justify-center gap-2">
            <IconClock size={18} />
            {t('Submitted — waiting for approval')}
          </span>
        </div>
      ) : (
        <Button size="lg" fullWidth icon={<IconCheck size={20} />} onClick={onReceive}>
          {t('Packing done — enter pieces')}
        </Button>
      )}
    </Card>
  );
}

// --------------------------------------------------------------------- QC tab
function QcList({ jobs, reload }: { jobs: Job[]; reload: () => void }) {
  if (jobs.length === 0) return <Nothing />;
  return (
    <div className="grid gap-3 md:grid-cols-2">
      {jobs.map((j) => (
        <QcCard key={j.line.id} job={j} onDone={reload} />
      ))}
    </div>
  );
}

function QcCard({ job, onDone }: { job: Job; onDone: () => void }) {
  const t = useT();
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  const pass = async () => {
    setBusy(true);
    try {
      const wid = await ensureMyWorker();
      await qcApprove(job.line, job.label, wid);
      toast.show(t('QC approved'));
      onDone();
    } catch (e: any) {
      toast.show(e?.message ?? String(e), { error: true });
    } finally {
      setBusy(false);
    }
  };
  return (
    <Card className="flex flex-col gap-3 p-4">
      <LotPhoto lot={job.lot} className="h-32 w-full" />
      <div className="font-head text-base font-bold text-ink">{job.label}</div>
      <Pieces n={piecesAt(job.line)} />
      <Button size="lg" fullWidth busy={busy} icon={<IconCheck size={20} />} onClick={pass}>
        {t('QC pass')}
      </Button>
    </Card>
  );
}

// --------------------------------------------------------------- incharge tab
/** Manager (incharge) department view — grouped like the admin's lot section,
 *  scoped to this manager's stage: lot header → colour/garment → line cards. */
function InchargeView({ role, jobs, reload }: { role: AppRole; jobs: Job[]; reload: () => void }) {
  const t = useT();
  const [receiving, setReceiving] = useState<Job | null>(null);
  if (jobs.length === 0)
    return <EmptyState icon={<IconCheck size={48} />} title={t('Nothing to assign or approve')} />;

  // jobs arrive sorted by lot (desc) then idx — group by lot, then by group.
  const order: Lot[] = [];
  const byLot = new Map<string, { lot: Lot; groups: Map<string, { group?: LotGroup; items: Job[] }> }>();
  for (const j of jobs) {
    let e = byLot.get(j.lot.id);
    if (!e) {
      e = { lot: j.lot, groups: new Map() };
      byLot.set(j.lot.id, e);
      order.push(j.lot);
    }
    const gid = j.group?.id ?? '_';
    let g = e.groups.get(gid);
    if (!g) {
      g = { group: j.group, items: [] };
      e.groups.set(gid, g);
    }
    g.items.push(j);
  }

  return (
    <>
      <div className="flex flex-col gap-7">
        {order.map((lot) => {
          const e = byLot.get(lot.id)!;
          return (
            <div key={lot.id} className="flex flex-col gap-2.5">
              <LotHeaderCard lot={lot} />
              {[...e.groups.values()].map((g, gi) => (
                <div key={gi} className="flex flex-col gap-2">
                  {g.group && (
                    <div className="px-1 pt-1 font-head text-sm font-bold text-ink">
                      {g.group.colour} {t(garmentLabel[g.group.type])}
                    </div>
                  )}
                  {g.items.map((j) => (
                    <InchargeLine
                      key={j.line.id}
                      job={j}
                      role={role}
                      onDone={reload}
                      onReceive={() => setReceiving(j)}
                    />
                  ))}
                </div>
              ))}
            </div>
          );
        })}
      </div>
      <ReceiveDialog
        job={receiving}
        max={receiving ? piecesAt(receiving.line) : 0}
        onClose={() => setReceiving(null)}
        onDone={reload}
        savedMessage="Received"
        onSave={
          receiving
            ? (qty, reason) => managerReceive(receiving.line, qty, reason, receiving.label)
            : undefined
        }
      />
    </>
  );
}

function LotHeaderCard({ lot }: { lot: Lot }) {
  const t = useT();
  const meta = [
    lot.challanNo ? `${t('Challan')} ${lot.challanNo}` : '',
    lot.colours.length ? lot.colours.join(', ') : '',
  ]
    .filter(Boolean)
    .join(' · ');
  return (
    <Card className="flex items-center gap-3 p-3">
      {lot.photoUrl && <LotPhoto lot={lot} className="h-[60px] w-[60px] shrink-0" />}
      <div className="min-w-0">
        <div className="font-head text-base font-extrabold text-ink">
          {t('Lot')} {lotLabel(lot.lotNo)}
        </div>
        {meta && <div className="truncate text-sm text-muted">{meta}</div>}
      </div>
    </Card>
  );
}

function InchargeLine({
  job,
  role,
  onDone,
  onReceive,
}: {
  job: Job;
  role: AppRole;
  onDone: () => void;
  onReceive: () => void;
}) {
  const t = useT();
  const toast = useToast();
  const workers = useWorkers().data;
  const names = useWorkerMap();
  const [busy, setBusy] = useState(false);

  const type: WorkType =
    role === 'stitch_incharge' ? (job.group?.type === 'pant' ? 'pant' : 'top') : role === 'trim_incharge' ? 'trim' : 'iron';
  const field: 'trimmer_id' | 'packer_id' = role === 'trim_incharge' ? 'trimmer_id' : 'packer_id';
  const assignedId: string | null =
    role === 'stitch_incharge'
      ? job.line.stage >= 1
        ? job.line.jobberId ?? null
        : null
      : role === 'trim_incharge'
        ? job.line.trimmerId ?? null
        : job.line.packerId ?? null;
  const options = useMemo(
    () => workers.filter((w) => w.isActive && w.types.includes(type)).map((w) => ({ value: w.id, label: w.fullName })),
    [workers, type],
  );

  const run = async (fn: () => Promise<unknown>, okMsg: string) => {
    setBusy(true);
    try {
      await fn();
      toast.show(t(okMsg));
      onDone();
    } catch (e: any) {
      toast.show(e?.message ?? String(e), { error: true });
    } finally {
      setBusy(false);
    }
  };

  const assign = (workerId: string) =>
    run(
      () =>
        role === 'stitch_incharge'
          ? assignStitch(job.line, workerId, job.label)
          : assignWorker(job.line, field, workerId, job.label),
      'Assigned',
    );
  const change = () =>
    run(() => (role === 'stitch_incharge' ? changeJobber(job.line, job.label) : changeWorker(job.line, field, job.label)), 'Removed');

  let control: React.ReactNode;
  if (job.line.isPending) {
    const reason = job.line.pendingReason ? ` · ${job.line.pendingReason}` : '';
    const who = (assignedId && names[assignedId]?.fullName) || '';
    control = (
      <div className="flex flex-col gap-2">
        <div className="rounded-md bg-warning-soft px-3 py-2.5 text-warning-ink">
          {who && <div className="text-xs font-bold">{t('Submitted by')} {who}</div>}
          <div className="text-sm font-semibold">
            {job.line.pendingQty} {t('pcs')}
            {reason}
          </div>
        </div>
        <div className="grid grid-cols-2 gap-2">
          <Button busy={busy} icon={<IconCheck size={18} />} onClick={() => run(() => approvePending(job.line, job.label), 'Submission approved')}>
            {t('Approve')}
          </Button>
          <Button variant="outline" disabled={busy} icon={<IconClose size={18} />} onClick={() => run(() => rejectPending(job.line, job.label), 'Submission rejected')}>
            {t('Reject')}
          </Button>
        </div>
      </div>
    );
  } else if (assignedId == null) {
    control =
      options.length === 0 ? (
        <p className="text-sm font-semibold text-danger">{t('No workers available for this job. Add one in Team.')}</p>
      ) : (
        <Select label={t('Assign jobber')} value="" disabled={busy} placeholder={t('Select')} options={options} onChange={(e) => e.target.value && assign(e.target.value)} />
      );
  } else {
    control = (
      <div className="flex flex-col gap-2">
        <div className="flex items-center gap-2 text-sm text-muted">
          <IconPerson size={18} className="shrink-0 text-primary" />
          <span className="flex-1 truncate">
            {t('Assigned to')} {names[assignedId]?.fullName ?? '—'}
          </span>
          <Button variant="ghost" size="sm" disabled={busy} onClick={change}>
            {t('Change')}
          </Button>
        </div>
        <Button size="md" fullWidth icon={<IconCheck size={18} />} onClick={onReceive}>
          {t('Done — enter pieces')}
        </Button>
      </div>
    );
  }

  return (
    <Card className="flex flex-col gap-2.5 p-3.5">
      <div className="num font-head text-sm font-bold text-ink">
        {job.line.size} · {piecesAt(job.line)} {t('pcs')}
      </div>
      {control}
    </Card>
  );
}

// ------------------------------------------------------------- create-lot tab
function CreateLotView({ lots }: { lots: Lot[] }) {
  const t = useT();
  return (
    <div className="flex flex-col gap-4">
      <Link href="/worker/new-lot" className="block">
        <Button size="lg" fullWidth icon={<IconPlus size={20} />} type="button" tabIndex={-1}>
          {t('New lot')}
        </Button>
      </Link>
      {lots.length > 0 && (
        <>
          <h2 className="font-head text-lg font-extrabold text-ink">{t('Recent lots')}</h2>
          <div className="grid gap-3 sm:grid-cols-2">
            {lots.slice(0, 30).map((lot) => (
              <Card key={lot.id} className="flex items-center gap-3">
                <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-primary/10 text-primary">
                  <IconShirt size={22} />
                </span>
                <div className="min-w-0 flex-1">
                  <div className="font-head font-bold text-ink">
                    {t('Lot')} {lotLabel(lot.lotNo)}
                  </div>
                  <div className="truncate text-sm text-muted">
                    {t('Design')} {lot.designNo} · {lot.colours.join(', ')}
                  </div>
                </div>
                <div className="shrink-0 text-xs text-muted">{dateOnly(lot.createdAt)}</div>
              </Card>
            ))}
          </div>
        </>
      )}
    </div>
  );
}
