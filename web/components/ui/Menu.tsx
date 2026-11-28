'use client';

import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { cn } from '@/lib/cn';

export interface MenuItem {
  label: string;
  icon?: React.ReactNode;
  onClick?: () => void;
  danger?: boolean;
  active?: boolean;
}

/** Lightweight dropdown menu anchored to a trigger. */
export function DropdownMenu({
  trigger,
  items,
  align = 'end',
  side = 'bottom',
  className,
  width = 'w-56',
}: {
  trigger: (props: { open: boolean; toggle: () => void }) => React.ReactNode;
  items: MenuItem[];
  align?: 'start' | 'end';
  side?: 'bottom' | 'top';
  className?: string;
  width?: string;
}) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) return;
    const onDoc = (e: MouseEvent) => {
      if (ref.current && !ref.current.contains(e.target as Node)) setOpen(false);
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return;
      setOpen(false);
      // trigger is rendered first in DOM order, ahead of the menu panel
      ref.current?.querySelector<HTMLElement>('button,[href],[tabindex]:not([tabindex="-1"])')?.focus();
    };
    document.addEventListener('mousedown', onDoc);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('mousedown', onDoc);
      document.removeEventListener('keydown', onKey);
    };
  }, [open]);

  return (
    <div ref={ref} className={cn('relative', className)}>
      {trigger({ open, toggle: () => setOpen((o) => !o) })}
      <AnimatePresence>
        {open && (
          <motion.div
            role="menu"
            initial={{ opacity: 0, y: side === 'bottom' ? -6 : 6, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: side === 'bottom' ? -6 : 6, scale: 0.98 }}
            transition={{ duration: 0.15, ease: [0.22, 1, 0.36, 1] }}
            className={cn(
              'absolute z-50 overflow-hidden rounded-lg border border-line bg-surface p-1.5 shadow-lg',
              width,
              align === 'end' ? 'right-0' : 'left-0',
              side === 'bottom' ? 'top-full mt-2' : 'bottom-full mb-2',
            )}
          >
            {items.map((it, i) => (
              <button
                key={i}
                role="menuitem"
                onClick={() => {
                  setOpen(false);
                  it.onClick?.();
                }}
                className={cn(
                  'flex min-h-[44px] w-full items-center gap-2.5 rounded-md px-2.5 py-2 text-left lg:min-h-0 text-sm font-medium transition',
                  it.danger ? 'text-danger hover:bg-danger-soft' : 'text-ink-2 hover:bg-surface-2 hover:text-ink',
                  it.active && 'bg-primary-soft text-primary',
                )}
              >
                {it.icon && <span className="shrink-0">{it.icon}</span>}
                {it.label}
              </button>
            ))}
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
