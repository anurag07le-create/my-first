'use client';

import { cn } from '@/lib/cn';

/** Standard page header: optional overline, title, subtitle, right-aligned actions. */
export function PageHeader({
  title,
  subtitle,
  overline,
  actions,
  back,
  className,
}: {
  title: string;
  subtitle?: string;
  overline?: string;
  actions?: React.ReactNode;
  back?: React.ReactNode;
  className?: string;
}) {
  return (
    <div className={cn('mb-6 flex flex-wrap items-end justify-between gap-4', className)}>
      <div className="flex min-w-0 items-center gap-3">
        {back}
        <div className="min-w-0">
          {overline && <div className="overline mb-1">{overline}</div>}
          <h1 className="font-head text-[26px] font-extrabold leading-tight tracking-tight text-ink sm:text-[30px]">
            {title}
          </h1>
          {subtitle && <p className="mt-1 text-sm text-muted">{subtitle}</p>}
        </div>
      </div>
      {actions && <div className="flex shrink-0 items-center gap-2">{actions}</div>}
    </div>
  );
}
