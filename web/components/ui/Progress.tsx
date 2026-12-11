'use client';

import { cn } from '@/lib/cn';
import type { Tone } from '@/components/ui/Badge';

const fills: Record<Tone, string> = {
  neutral: 'bg-ink-2',
  accent: 'bg-primary',
  success: 'bg-success',
  warning: 'bg-warning',
  danger: 'bg-danger',
  info: 'bg-info',
};

/** Slim tonal progress bar (0..1 or value/max). */
export function ProgressBar({
  value,
  max = 1,
  tone = 'accent',
  className,
}: {
  value: number;
  max?: number;
  tone?: Tone;
  className?: string;
}) {
  const pct = Math.max(0, Math.min(100, (value / (max || 1)) * 100));
  return (
    <div className={cn('h-1.5 w-full overflow-hidden rounded-pill bg-surface-3', className)}>
      <div
        className={cn('h-full rounded-pill transition-[width] duration-500 ease-emphasized', fills[tone])}
        style={{ width: `${pct}%` }}
      />
    </div>
  );
}
