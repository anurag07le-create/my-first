'use client';

import { cn } from '@/lib/cn';

interface CardProps extends React.HTMLAttributes<HTMLDivElement> {
  interactive?: boolean;
  padding?: string;
}

/** Rounded, soft-shadow surface card (ported from AppCard). */
export function Card({ interactive, padding = 'p-4', className, children, ...rest }: CardProps) {
  return (
    <div
      className={cn(
        'rounded-lg bg-surface shadow-soft border border-line/60',
        interactive && 'cursor-pointer transition hover:shadow-soft-lg hover:-translate-y-0.5',
        padding,
        className,
      )}
      {...rest}
    >
      {children}
    </div>
  );
}

export function SectionTitle({ children, className }: { children: React.ReactNode; className?: string }) {
  return (
    <h2 className={cn('font-head text-base font-bold text-ink pt-4 pb-2', className)}>{children}</h2>
  );
}
