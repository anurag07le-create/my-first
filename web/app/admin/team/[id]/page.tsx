'use client';

import Link from 'next/link';
import { useParams } from 'next/navigation';
import { useMemo, useState } from 'react';
import { Avatar } from '@/components/ui/Avatar';
import { StatusPill } from '@/components/ui/Badge';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { EmptyState } from '@/components/ui/EmptyState';
import { PageHeader } from '@/components/ui/PageHeader';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { IconCheck, IconChevronLeft } from '@/components/icons';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { useLotGroups, useLots, useWorkerLines, useWorkers } from '@/lib/hooks/data';
import { managerReceive } from '@/lib/db/lots';
import { lotLabel } from '@/lib/format';
import { garmentLabel, lotIsClosed, readOnly, workTypeLabel, type Lot, type LotLine } from '@/lib/types';
import { ReceiveDialog } from '@/app/worker/_ReceiveDialog';
import { piecesAt } from '@/app/worker/_lib';
import { WorkerFormDialog } from '../_WorkerForm';

/** Stage of the worker's own role on the line: stitching 1, trimming 3, packing 4. */
function roleStageOf(x: LotLine, workerId: string): number | null {
  if (x.jobberId === workerId) return 1;
  if (x.trimmerId === workerId) return 3;
  if (x.packerId === workerId) return 4;
  return null;
}

const ROLE_NAME: Record<number, string> = { 1: 'Stitching', 3: 'Trimming', 4: 'Packing' };

/** Pieces the worker handed on (output of their stage). */
const piecesDone = (x: LotLine, rs: number) => (rs === 1 ? x.q2 : rs === 3 ? x.q3 : x.currentQty);

interface Item {
  lot: Lot;
  line: LotLine;
  roleStage: number;
}

export default function WorkerDetailPage() {
  const t = useT();
  const params = useParams<{ id: string }>();
  const id = params?.id as string;
  const { profile } = useAuth();
  const ro = readOnly(profile);
  const workers = useWorkers();
  const lots = useLots();
  const linesQ = useWorkerLines(id);
  const [editing, setEditing] = useState(false);
  const [receiving, setReceiving] = useState<{ line: LotLine; label: string } | null>(null);

  const worker = workers.data.find((w) => w.id === id);

  const { active, done } = useMemo(() => {
    const lotMap = new Map(lots.data.map((l) => [l.id, l]));
    const a: Item[] = [];
    const d: Item[] = [];
    for (const x of linesQ.data) {
      const lot = lotMap.get(x.lotId);
      const rs = roleStageOf(x, id);
      if (!lot || rs == null) continue;
      const item = { lot, line: x, roleStage: rs };
      if (!lotIsClosed(lot) && x.stage <= rs) a.push(item);
      else d.push(item);
    }
    const byLot = (p: Item, q: Item) => q.lot.lotNo - p.lot.lotNo;
    return { active: a.sort(byLot), done: d.sort(byLot) };
  }, [lots.data, linesQ.data, id]);

  const back = (
    <Link href="/admin/team" aria-label="Back" className="-ml-1 rounded-md p-1.5 text-muted hover:bg-surface-2 hover:text-ink">
      <IconChevronLeft size={22} />
    </Link>
  );

  if ((workers.loading && !workers.data.length) || (linesQ.loading && !linesQ.data.length) || lots.loading) {
    return <LoadingView />;
  }
  if (linesQ.error) return <ErrorView message={linesQ.error} onRetry={linesQ.reload} />;
  if (!worker) {
    return (
      <>
        <PageHeader title={t('Team')} back={back} />
        <EmptyState title={t('Person not found')} />
      </>
    );
  }

  return (
    <div>
      <PageHeader
        title={worker.fullName}
        back={back}
        actions={
          <Button variant="outline" onClick={() => setEditing(true)}>
            {t('Edit')}
          </Button>
        }
      />

      <Card className="mb-6 flex items-center gap-4">
        <Avatar path={worker.photoUrl} name={worker.fullName} size={56} />
        <div className="min-w-0">
          <div className="num text-sm text-muted">
            {worker.mobile}
            {worker.alterNo && <span> · #{worker.alterNo}</span>}
          </div>
          <div className="mt-2 flex flex-wrap gap-1.5">
            {worker.types.map((x) => (
              <StatusPill key={x} className="bg-primary/10 text-primary">
                {t(workTypeLabel[x])}
              </StatusPill>
            ))}
          </div>
        </div>
      </Card>

      <h2 className="mb-3 font-head text-lg font-extrabold text-ink">
        {t('Active work')} ({active.length})
      </h2>
      {active.length === 0 ? (
        <p className="mb-6 text-sm text-muted">{t('No active work')}</p>
      ) : (
        <div className="mb-8 grid gap-3 md:grid-cols-2 xl:grid-cols-3">
          {active.map((i) => (
            <WorkCard key={i.line.id} item={i} ro={ro} onReceive={(label) => setReceiving({ line: i.line, label })} />
          ))}
        </div>
      )}

      <h2 className="mb-3 font-head text-lg font-extrabold text-ink">
        {t('Closed work')} ({done.length})
      </h2>
      {done.length === 0 ? (
        <p className="text-sm text-muted">{t('No closed work')}</p>
      ) : (
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
          {done.map((i) => (
            <WorkCard key={i.line.id} item={i} ro closed />
          ))}
        </div>
      )}

      <ReceiveDialog
        job={receiving}
        max={receiving ? piecesAt(receiving.line) : 0}
        onClose={() => setReceiving(null)}
        onDone={linesQ.reload}
        savedMessage="Received"
        onSave={receiving ? (qty, reason) => managerReceive(receiving.line, qty, reason, receiving.label) : undefined}
      />
      <WorkerFormDialog open={editing} onClose={() => setEditing(false)} worker={worker} />
    </div>
  );
}

function WorkCard({
  item,
  ro,
  closed,
  onReceive,
}: {
  item: Item;
  ro: boolean;
  closed?: boolean;
  onReceive?: (label: string) => void;
}) {
  const t = useT();
  const groups = useLotGroups(item.lot.id).data;
  const g = groups?.find((x) => x.id === item.line.groupId);
  const x = item.line;
  const label = `Lot ${lotLabel(item.lot.lotNo)}${g ? ` · ${g.colour} ${garmentLabel[g.type]}` : ''} · ${x.size}`;
  const canReceive = !closed && !ro && x.stage === item.roleStage && !!onReceive;
  const pcs = closed ? piecesDone(x, item.roleStage) : piecesAt(x);

  return (
    <Card className="flex flex-col gap-2 p-4">
      <div className="flex items-start justify-between gap-2">
        <Link href={`/admin/lots/${item.lot.id}`} className="font-head text-[15px] font-bold text-ink hover:underline">
          {label}
        </Link>
        <StatusPill className="shrink-0 bg-primary/10 text-primary">{t(ROLE_NAME[item.roleStage])}</StatusPill>
      </div>
      <div className="num font-head text-xl font-extrabold text-ink">
        {pcs} {t('pcs')}
      </div>
      {closed && lotIsClosed(item.lot) && <div className="text-sm text-muted">{t('Lot closed')}</div>}
      {!closed && x.stage < item.roleStage && <div className="text-sm text-muted">{t('Not at this stage yet')}</div>}
      {canReceive && (
        <Button fullWidth icon={<IconCheck size={18} />} onClick={() => onReceive!(label)}>
          {t('Done — enter pieces')}
        </Button>
      )}
    </Card>
  );
}
