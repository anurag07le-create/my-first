'use client';

import { forwardRef, useId } from 'react';
import { cn } from '@/lib/cn';
import { IconChevronDown } from '@/components/icons';

interface Opt {
  value: string;
  label: string;
}

interface SelectProps extends React.SelectHTMLAttributes<HTMLSelectElement> {
  label?: string;
  error?: string | null;
  options: Opt[];
  placeholder?: string;
}

export const Select = forwardRef<HTMLSelectElement, SelectProps>(function Select(
  { label, error, options, placeholder, className, id, ...rest },
  ref,
) {
  const auto = useId();
  const inputId = id || rest.name || auto;
  return (
    <div className="w-full">
      {label && (
        <label htmlFor={inputId} className="mb-1.5 block text-[13px] font-semibold text-ink-2">
          {label}
        </label>
      )}
      <div className="relative">
        <select
          ref={ref}
          id={inputId}
          className={cn(
            'w-full h-11 appearance-none rounded-md bg-surface-2 text-ink border border-line px-3.5 pr-10 outline-none transition-[border-color,box-shadow,background] duration-150',
            'focus:border-primary/70 focus:bg-surface focus:ring-4 focus:ring-primary/15',
            error && 'border-danger/60',
            className,
          )}
          {...rest}
        >
          {placeholder && <option value="">{placeholder}</option>}
          {options.map((o) => (
            <option key={o.value} value={o.value}>
              {o.label}
            </option>
          ))}
        </select>
        <IconChevronDown
          size={18}
          className="pointer-events-none absolute right-3 top-1/2 -translate-y-1/2 text-muted"
        />
      </div>
      {error && <p className="mt-1.5 text-[13px] font-medium text-danger">{error}</p>}
    </div>
  );
});
