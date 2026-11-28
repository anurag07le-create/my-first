'use client';

import { cn } from '@/lib/cn';

interface CardProps extends React.HTMLAttributes<HTMLDivElement> {
  interactive?: boolean;
  /** 'default' hairline+shadow, 'elevated' more lift, 'inset' sunken, 'flush' no padding wrapper */
  variant?: 'default' | 'elevated' | 'inset';
  padding?: string;
}

/** Rounded surface card with a hairline border and soft depth. */
export function Card({ interactive, variant = 'default', padding = 'p-5', className, children, ...rest }: CardProps) {
  return (
    <div
      className={cn(
        'rounded-lg border bg-surface transition duration-200 ease-emphasized',
        variant === 'default' && 'border-line shadow-sm',
        variant === 'elevated' && 'border-line shadow-md',
        variant === 'inset' && 'border-line/70 bg-surface-2 shadow-none',
        interactive && 'cursor-pointer hover:-translate-y-0.5 hover:border-line-strong hover:shadow-md',
        padding,
        className,
      )}
      {...rest}
    >
      {children}
    </div>
  );
}

/** A titled section container with an optional action area. */
export function Panel({
  title,
  overline,
  actions,
  children,
  className,
  bodyClassName,
}: {
  title?: React.ReactNode;
  overline?: string;
  actions?: React.ReactNode;
  children: React.ReactNode;
  className?: string;
  bodyClassName?: string;
}) {
  return (
    <section className={cn('rounded-lg border border-line bg-surface shadow-sm', className)}>
      {(title || actions) && (
        <header className="flex items-center justify-between gap-3 border-b border-line px-5 py-3.5">
          <div className="min-w-0">
            {overline && <div className="overline mb-0.5">{overline}</div>}
            {title && <h2 className="font-head text-[15px] font-bold text-ink">{title}</h2>}
          </div>
          {actions && <div className="flex shrink-0 items-center gap-2">{actions}</div>}
        </header>
      )}
      <div className={cn('p-5', bodyClassName)}>{children}</div>
    </section>
  );
}

export function SectionTitle({ children, className }: { children: React.ReactNode; className?: string }) {
  return <h2 className={cn('font-head text-base font-bold text-ink pt-5 pb-2.5', className)}>{children}</h2>;
}
