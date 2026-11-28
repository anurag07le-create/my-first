'use client';

import { useMemo, useState } from 'react';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { useLots } from '@/lib/hooks/data';
import { useRealtimeList } from '@/lib/hooks/useRealtime';
import { parseLotGroup, parseLotLine, appRoleLabel, lotIsClosed, garmentLabel, workerStages } from '@/lib/types';
import type { Lot, LotGroup, LotLine } from '@/lib/types';
import { lotLabel, dateOnly } from '@/lib/format';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingView, ErrorView } from '@/components/ui/Spinner';
import { IconCheck, IconClock, IconShirt } from '@/components/icons';
import { Button } from '@/components/ui/Button';
import { useToast } from '@/components/ui/Toast';
import { SupaImage } from '@/components/SupaImage';
import { BUCKETS } from '@/lib/db/storage';
import { ensureMyWorker, recordReceived } from '@/lib/db/lots';
import { piecesAt, doneLabel } from './_lib';
import { ReceiveDialog } from './_ReceiveDialog';

interface Job {
  lot: Lot;
  line: LotLine;
  group?: LotGroup;
  label: string;
}

export default function WorkerHomePage() {
  const t = useT();
  const { profile } = useAuth();
  const role = profile?.role ?? null;
  const stages = useMemo(() => (profile ? workerStages(profile) : []), [profile]);
  const hasStages = stages.length > 0;
  const lots = useLots();
  const lines = useRealtimeList<LotLine>({
    table: 'lot_lines',
    parse: parseLotLine,
    order: { column: 'idx', ascending: true },
    enabled: hasStages,
  });
  const groups = useRealtimeList<LotGroup>({
    table: 'lot_groups',
    parse: parseLotGroup,
    enabled: hasStages,
  });
  const [receiving, setReceiving] = useState<Job | null>(null);

  const jobs = useMemo<Job[]>(() => {
    if (!hasStages) return [];
    const lotMap = new Map(lots.data.map((l) => [l.id, l]));
    const gm = new Map(groups.data.map((g) => [g.id, g]));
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
  }, [hasStages, stages, lots.data, lines.data, groups.data, t]);

  const subtitle = [role ? t(appRoleLabel[role]) : '', profile?.fullName ?? ''].filter(Boolean).join(' · ');

  if (lots.loading || (hasStages && (lines.loading || groups.loading))) return <LoadingView />;
  if (lots.error) return <ErrorView message={lots.error} onRetry={lots.reload} />;
  if (hasStages && lines.error) return <ErrorView message={lines.error} onRetry={lines.reload} />;

  // Cutting (and any role with no actionable stage): recent lots, read-only.
  if (!hasStages) {
    return (
      <div className="mx-auto w-full max-w-3xl">
        <PageHeader title={t('My work')} subtitle={subtitle} />
        {role === 'cutting' && lots.data.length > 0 ? (
          <>
            <h2 className="mb-3 font-head text-lg font-extrabold text-ink">{t('Recent lots')}</h2>
            <div className="grid gap-3 sm:grid-cols-2">
              {lots.data.slice(0, 30).map((lot) => (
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
        ) : (
          <EmptyState icon={<IconCheck size={48} />} title={t('Nothing waiting')} />
        )}
      </div>
    );
  }

  return (
    <div className="mx-auto w-full max-w-3xl">
      <PageHeader title={t('My work')} subtitle={subtitle} />
      <h2 className="mb-3 font-head text-lg font-extrabold text-ink">
        {t('My jobs today')} ({jobs.length})
      </h2>
      {jobs.length === 0 ? (
        <EmptyState icon={<IconCheck size={48} />} title={t('Nothing waiting')} />
      ) : (
        <div className="grid gap-3 md:grid-cols-2">
          {jobs.map((j) => (
            <JobCard key={j.line.id} job={j} onEnter={() => setReceiving(j)} onDone={() => lines.reload()} />
          ))}
        </div>
      )}
      <ReceiveDialog
        job={receiving}
        max={receiving ? piecesAt(receiving.line) : 0}
        onClose={() => setReceiving(null)}
        onDone={() => lines.reload()}
      />
    </div>
  );
}

function JobCard({ job, onEnter, onDone }: { job: Job; onEnter: () => void; onDone: () => void }) {
  const t = useT();
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  const isQc = job.line.stage === 2;
  const pcs = piecesAt(job.line);

  // QC: submit a pending at the QC stage (stamping this worker) for admin approval.
  const submitQc = async () => {
    setBusy(true);
    try {
      const wid = await ensureMyWorker();
      await recordReceived(job.line, pcs, null, job.label, '', wid);
      toast.show(t('Submitted for approval'));
      onDone();
    } catch (e: any) {
      toast.show(e?.message ?? String(e), { error: true });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card className="flex flex-col gap-3 p-4">
      {job.lot.photoUrl && (
        <SupaImage
          bucket={BUCKETS.lot}
          path={job.lot.photoUrl}
          rounded="rounded-md"
          fit="cover"
          className="h-32 w-full"
        />
      )}
      <div className="font-head text-base font-bold text-ink">{job.label}</div>
      <div className="num text-3xl font-extrabold text-ink">
        {pcs} <span className="text-base font-bold text-muted">{t('pieces')}</span>
      </div>
      {job.line.isPending ? (
        <div className="flex items-center justify-center gap-2 rounded-md bg-warning-soft px-3 py-3.5 text-center text-sm font-bold text-warning-ink">
          <IconClock size={18} />
          <span>{t('Submitted — waiting for approval')}</span>
        </div>
      ) : isQc ? (
        <Button size="lg" fullWidth busy={busy} icon={<IconCheck size={20} />} onClick={submitQc}>
          {t('Send QC for approval')}
        </Button>
      ) : (
        <Button size="lg" fullWidth icon={<IconCheck size={20} />} onClick={onEnter}>
          {t(doneLabel(job.line.stage))}
        </Button>
      )}
    </Card>
  );
}
