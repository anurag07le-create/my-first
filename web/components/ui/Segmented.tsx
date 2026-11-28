'use client';

import { cn } from '@/lib/cn';

interface Seg {
  value: string;
  label: React.ReactNode;
}

/** Segmented control / tab switcher (e.g. Paid/Unpaid/All, stage tabs). */
export function Segmented({
  value,
  onChange,
  options,
  className,
  size = 'md',
}: {
  value: string;
  onChange: (v: string) => void;
  options: Seg[];
  className?: string;
  size?: 'sm' | 'md';
}) {
  return (
    <div className={cn('inline-flex rounded-md bg-field p-1', className)}>
      {options.map((o) => (
        <button
          key={o.value}
          onClick={() => onChange(o.value)}
          className={cn(
            'rounded-[10px] font-head font-semibold transition whitespace-nowrap',
            size === 'sm' ? 'px-3 py-1.5 text-sm' : 'px-4 py-2 text-[15px]',
            value === o.value ? 'bg-surface text-primary shadow-soft' : 'text-muted hover:text-ink',
          )}
        >
          {o.label}
        </button>
      ))}
    </div>
  );
}

/** Multi-select chip group (e.g. work types). */
export function ChipGroup({
  selected,
  onToggle,
  options,
  className,
}: {
  selected: string[];
  onToggle: (v: string) => void;
  options: Seg[];
  className?: string;
}) {
  return (
    <div className={cn('flex flex-wrap gap-2', className)}>
      {options.map((o) => {
        const on = selected.includes(o.value);
        return (
          <button
            key={o.value}
            type="button"
            onClick={() => onToggle(o.value)}
            className={cn(
              'rounded-pill border px-3.5 py-1.5 text-sm font-semibold transition',
              on
                ? 'border-primary bg-primary/10 text-primary'
                : 'border-line bg-field text-muted hover:text-ink',
            )}
          >
            {o.label}
          </button>
        );
      })}
    </div>
  );
}
