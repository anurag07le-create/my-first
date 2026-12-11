'use client';

import { cn } from '@/lib/cn';
import type { Tone } from '@/components/ui/Badge';
import { Trend, Sparkline } from '@/components/ui/Sparkline';

/** Back-compat compact stat tile (keeps {label,value,color,icon}). */
export function StatTile({
  label,
  value,
  color = 'rgb(var(--accent))',
  icon,
  className,
}: {
  label: string;
  value: string;
  color?: string;
  icon?: React.ReactNode;
  className?: string;
}) {
  return (
    <div
      className={cn(
        'group relative overflow-hidden rounded-lg border border-line bg-surface p-4 shadow-sm transition hover:-translate-y-0.5 hover:shadow-md',
        className,
      )}
    >
      {icon && (
        <div
          className="mb-3 inline-flex h-9 w-9 items-center justify-center rounded-md"
          style={{ color, backgroundColor: `color-mix(in srgb, ${color} 14%, transparent)` }}
        >
          {icon}
        </div>
      )}
      <div className="num text-[26px] font-bold leading-none text-ink">{value}</div>
      <div className="mt-1.5 text-[13px] text-muted">{label}</div>
    </div>
  );
}

const toneStyles: Record<Tone, { chip: string }> = {
  neutral: { chip: 'bg-surface-2 text-ink-2' },
  accent: { chip: 'bg-primary-soft text-primary' },
  success: { chip: 'bg-success-soft text-success' },
  warning: { chip: 'bg-warning-soft text-warning' },
  danger: { chip: 'bg-danger-soft text-danger' },
  info: { chip: 'bg-info-soft text-info' },
};

/** Richer KPI tile: overline label, big mono value, icon, optional trend + sparkline. */
export function KpiTile({
  label,
  value,
  icon,
  tone = 'accent',
  trend,
  spark,
  sub,
  onClick,
  className,
}: {
  label: string;
  value: string;
  icon?: React.ReactNode;
  tone?: Tone;
  trend?: number;
  spark?: number[];
  sub?: React.ReactNode;
  onClick?: () => void;
  className?: string;
}) {
  const Comp = onClick ? 'button' : 'div';
  return (
    <Comp
      onClick={onClick}
      className={cn(
        'group relative flex flex-col overflow-hidden rounded-lg border border-line bg-surface p-5 text-left shadow-sm transition duration-200 ease-emphasized',
        onClick && 'cursor-pointer hover:-translate-y-0.5 hover:border-line-strong hover:shadow-md',
        className,
      )}
    >
      <div className="flex items-start justify-between gap-2">
        <span className="overline">{label}</span>
        {icon && (
          <span className={cn('inline-flex h-8 w-8 items-center justify-center rounded-md', toneStyles[tone].chip)}>
            {icon}
          </span>
        )}
      </div>
      <div className="mt-3 flex items-end gap-2">
        <span className="num text-[30px] font-bold leading-none text-ink">{value}</span>
        {typeof trend === 'number' && <Trend value={trend} className="mb-1" />}
      </div>
      <div className="mt-2 flex items-end justify-between gap-2">
        <span className="text-[13px] text-muted">{sub}</span>
        {spark && <Sparkline data={spark} className="opacity-90" />}
      </div>
    </Comp>
  );
}
