'use client';

import { StatusPill } from '@/components/ui/Badge';
import { useT } from '@/lib/i18n/context';
import { lotIsClosed, type Lot } from '@/lib/types';

const STAGE_LABEL: Record<number, string> = { 1: 'Stitching', 2: 'QC', 3: 'Trimming', 4: 'Press', 5: 'Packed' };

/** Age colour for an open / in-working lot: green ≤10 days old, amber ≤25, red beyond. */
function ageColours(createdAt: Date | string | null | undefined): [string, string] {
  const ms = createdAt ? new Date(createdAt).getTime() : NaN;
  const days = Number.isNaN(ms) ? 0 : Math.floor((Date.now() - ms) / 86_400_000);
  if (days > 25) return ['#BE123C', '#FFE4E6']; // red
  if (days > 10) return ['#B45309', '#FEF3C7']; // amber
  return ['#059669', '#D1FAE5']; // green
}

/**
 * Lot status pill: "Closed" (grey) when closed; otherwise the current stage
 * ("Open" until any piece starts) coloured by how long the lot has been open.
 * `stage` is the earliest started stage across the lot's lines (0 = none started).
 */
export function LotStatus({ lot, stage = 0 }: { lot: Lot; stage?: number }) {
  const t = useT();
  if (lotIsClosed(lot)) return <StatusPill fg="#6B7280" bg="#F1F2F6">{t('Closed')}</StatusPill>;
  const [fg, bg] = ageColours(lot.createdAt);
  const label = stage >= 1 ? t(STAGE_LABEL[stage] ?? 'Packed') : t('Open');
  return <StatusPill fg={fg} bg={bg}>{label}</StatusPill>;
}
