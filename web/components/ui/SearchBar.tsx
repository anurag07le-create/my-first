'use client';

import { cn } from '@/lib/cn';
import { IconSearch, IconClose } from '@/components/icons';
import { useT } from '@/lib/i18n/context';

export function SearchBar({
  value,
  onChange,
  placeholder,
  className,
  kbd,
}: {
  value: string;
  onChange: (v: string) => void;
  placeholder?: string;
  className?: string;
  kbd?: boolean;
}) {
  const t = useT();
  return (
    <div className={cn('group relative', className)}>
      <IconSearch
        size={17}
        className="pointer-events-none absolute left-3.5 top-1/2 -translate-y-1/2 text-muted transition group-focus-within:text-primary"
      />
      <input
        value={value}
        onChange={(e) => onChange(e.target.value)}
        placeholder={placeholder}
        className="h-11 w-full rounded-md border border-line bg-surface-2 pl-10 pr-10 text-ink placeholder:text-muted/80 outline-none transition-[border-color,box-shadow,background] duration-150 focus:border-primary/70 focus:bg-surface focus:ring-4 focus:ring-primary/15"
      />
      {value ? (
        <button
          onClick={() => onChange('')}
          className="absolute right-0.5 top-1/2 inline-flex h-11 w-11 -translate-y-1/2 items-center justify-center rounded-md text-muted hover:bg-surface-3 hover:text-ink"
          aria-label={t('Clear')}
        >
          <IconClose size={16} />
        </button>
      ) : (
        kbd && (
          <kbd className="pointer-events-none absolute right-3 top-1/2 hidden -translate-y-1/2 rounded border border-line bg-surface px-1.5 py-0.5 text-[11px] font-semibold text-muted num sm:block">
            ⌘K
          </kbd>
        )
      )}
    </div>
  );
}
