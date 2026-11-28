'use client';

import { cn } from '@/lib/cn';
import { stageChipColors, stageLabel } from '@/lib/stages';

/** Coloured pill for status (ported from StatusPill). */
export function StatusPill({
  children,
  fg,
  bg,
  className,
}: {
  children: React.ReactNode;
  fg?: string;
  bg?: string;
  className?: string;
}) {
  return (
    <span
      className={cn('inline-flex items-center rounded-pill px-2.5 py-1 text-xs font-bold', className)}
      style={fg || bg ? { color: fg, backgroundColor: bg } : undefined}
    >
      {children}
    </span>
  );
}

/** Chip for a line's stage. */
export function StageChip({ stage, className }: { stage: number; className?: string }) {
  const { fg, bg } = stageChipColors(stage);
  return (
    <StatusPill fg={fg} bg={bg} className={className}>
      {stageLabel(stage)}
    </StatusPill>
  );
}

/** Small count badge (e.g. pending approvals). */
export function CountBadge({ count, className }: { count: number; className?: string }) {
  if (count <= 0) return null;
  return (
    <span
      className={cn(
        'inline-flex min-w-[20px] h-5 items-center justify-center rounded-pill bg-warning px-1.5 text-[11px] font-bold text-white',
        className,
      )}
    >
      {count}
    </span>
  );
}
