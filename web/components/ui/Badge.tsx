'use client';

import { cn } from '@/lib/cn';
import { stageChipColors, stageLabel } from '@/lib/stages';

export type Tone = 'neutral' | 'accent' | 'success' | 'warning' | 'danger' | 'info';

const toneClasses: Record<Tone, string> = {
  neutral: 'bg-surface-2 text-ink-2 ring-1 ring-inset ring-line-strong/60',
  accent: 'bg-primary-soft text-primary',
  success: 'bg-success-soft text-success-ink',
  warning: 'bg-warning-soft text-warning-ink',
  danger: 'bg-danger-soft text-danger-ink',
  info: 'bg-info-soft text-info-ink',
};

/** Tonal badge. Prefer `tone`; `fg`/`bg` kept for back-compat (raw colours). */
export function Badge({
  children,
  tone = 'neutral',
  dot,
  className,
}: {
  children: React.ReactNode;
  tone?: Tone;
  dot?: boolean;
  className?: string;
}) {
  return (
    <span
      className={cn(
        'inline-flex items-center gap-1.5 rounded-pill px-2.5 py-1 text-[11.5px] font-bold leading-none',
        toneClasses[tone],
        className,
      )}
    >
      {dot && <span className="h-1.5 w-1.5 rounded-full bg-current" />}
      {children}
    </span>
  );
}

/** Back-compat pill that accepts explicit fg/bg colours. */
export function StatusPill({
  children,
  fg,
  bg,
  tone,
  className,
}: {
  children: React.ReactNode;
  fg?: string;
  bg?: string;
  tone?: Tone;
  className?: string;
}) {
  if (tone) return <Badge tone={tone} className={className}>{children}</Badge>;
  return (
    <span
      className={cn('inline-flex items-center rounded-pill px-2.5 py-1 text-[11.5px] font-bold leading-none', className)}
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

export function CountBadge({ count, className }: { count: number; className?: string }) {
  if (count <= 0) return null;
  return (
    <span
      className={cn(
        'inline-flex min-w-[18px] h-[18px] items-center justify-center rounded-pill bg-primary px-1 text-[11px] font-bold leading-none text-primary-fg num',
        className,
      )}
    >
      {count}
    </span>
  );
}
