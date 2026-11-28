'use client';

import { useState } from 'react';
import { Avatar } from '@/components/ui/Avatar';
import { StageChip } from '@/components/ui/Badge';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { useToast } from '@/components/ui/Toast';
import { SupaImage } from '@/components/SupaImage';
import { IconCheck, IconClose } from '@/components/icons';
import { approvePending, rejectPending } from '@/lib/db/lots';
import { BUCKETS } from '@/lib/db/storage';
import { lotLabel } from '@/lib/format';
import { useT } from '@/lib/i18n/context';
import type { Lot, LotLine, Worker } from '@/lib/types';

/** Worker who holds the line at its current stage (mirrors the Flutter screen). */
function workerIdFor(line: LotLine): string | null {
  switch (line.stage) {
    case 1:
      return line.jobberId;
    case 3:
      return line.trimmerId;
    default:
      return line.packerId;
  }
}

export function ApprovalCard({
  line,
  lot,
  workers,
}: {
  line: LotLine;
  lot?: Lot;
  workers: Record<string, Worker>;
}) {
  const t = useT();
  const toast = useToast();
  const [busy, setBusy] = useState<'approve' | 'reject' | null>(null);

  const wid = workerIdFor(line);
  const worker = wid ? workers[wid] : undefined;
  const title = lot ? `Lot ${lotLabel(lot.lotNo)} · ${line.size}` : line.size;
  const reason = (line.pendingReason ?? '').trim();

  async function act(kind: 'approve' | 'reject') {
    setBusy(kind);
    try {
      if (kind === 'approve') {
        await approvePending(line, title);
        toast.show(t('Submission approved'));
      } else {
        await rejectPending(line, title);
        toast.show(t('Submission rejected'));
      }
    } catch (e) {
      toast.show(String((e as Error)?.message ?? e), { error: true });
      setBusy(null);
    }
  }

  return (
    <Card className="flex flex-col gap-3">
      <div className="flex items-start justify-between gap-2">
        <div className="min-w-0">
          <div className="truncate font-head text-base font-bold text-ink">{title}</div>
          {lot?.designNo ? (
            <div className="truncate text-xs text-ink-soft">{lot.designNo}</div>
          ) : null}
        </div>
        <StageChip stage={line.stage} />
      </div>

      {worker ? (
        <div className="flex items-center gap-2">
          <Avatar path={worker.photoUrl || null} name={worker.fullName} size={28} />
          <span className="truncate text-sm text-ink-soft">{worker.fullName}</span>
        </div>
      ) : null}

      <div className="text-xs font-medium text-ink-soft">{t('Submitted — waiting for approval')}</div>

      <div className="flex items-start gap-3">
        {line.pendingPhoto ? (
          <SupaImage
            bucket={BUCKETS.lot}
            path={line.pendingPhoto}
            width={80}
            height={80}
            rounded="rounded-md"
          />
        ) : null}
        <div className="min-w-0">
          <div className="font-head text-2xl font-extrabold text-ink">
            {line.pendingQty ?? 0} <span className="text-sm font-semibold text-ink-soft">{t('pieces')}</span>
          </div>
          {reason ? (
            <div className="mt-0.5 text-sm text-warning">
              {t('Reason')}: {reason}
            </div>
          ) : null}
        </div>
      </div>

      <div className="mt-auto grid grid-cols-2 gap-2 pt-1">
        <Button
          icon={<IconCheck size={18} />}
          busy={busy === 'approve'}
          disabled={busy !== null}
          onClick={() => act('approve')}
          aria-label={t('Approve submission')}
          fullWidth
        >
          {t('Approve')}
        </Button>
        <Button
          variant="outline"
          icon={<IconClose size={18} />}
          busy={busy === 'reject'}
          disabled={busy !== null}
          onClick={() => act('reject')}
          aria-label={t('Reject submission')}
          fullWidth
        >
          {t('Reject')}
        </Button>
      </div>
    </Card>
  );
}
