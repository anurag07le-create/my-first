'use client';

import { useId } from 'react';
import { motion } from 'framer-motion';
import { cn } from '@/lib/cn';

interface Seg {
  value: string;
  label: React.ReactNode;
}

/** Segmented control with a sliding active thumb. */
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
  const id = useId();
  return (
    <div
      className={cn(
        'inline-flex items-center gap-0.5 rounded-md border border-line bg-surface-2 p-1',
        className,
      )}
    >
      {options.map((o) => {
        const active = value === o.value;
        return (
          <button
            key={o.value}
            onClick={() => onChange(o.value)}
            className={cn(
              'relative rounded-[8px] font-head font-semibold transition-colors whitespace-nowrap',
              size === 'sm' ? 'px-3 py-1.5 text-[13px]' : 'px-3.5 py-2 text-sm',
              active ? 'text-ink' : 'text-muted hover:text-ink',
            )}
          >
            {active && (
              <motion.span
                layoutId={`seg-${id}`}
                transition={{ type: 'spring', stiffness: 420, damping: 36 }}
                className="absolute inset-0 rounded-[8px] bg-surface shadow-sm"
              />
            )}
            <span className="relative">{o.label}</span>
          </button>
        );
      })}
    </div>
  );
}

/** Multi-select chip group. */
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
              'rounded-pill border px-3.5 py-1.5 text-[13px] font-semibold transition',
              on
                ? 'border-primary bg-primary-soft text-primary'
                : 'border-line bg-surface-2 text-muted hover:border-line-strong hover:text-ink',
            )}
          >
            {o.label}
          </button>
        );
      })}
    </div>
  );
}
