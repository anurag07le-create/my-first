'use client';

import { cn } from '@/lib/cn';

export function EmptyState({
  icon,
  title,
  subtitle,
  action,
  className,
}: {
  icon?: React.ReactNode;
  title: string;
  subtitle?: string;
  action?: React.ReactNode;
  className?: string;
}) {
  return (
    <div className={cn('flex flex-col items-center justify-center gap-3 px-6 py-16 text-center animate-fade-up', className)}>
      <div className="relative mb-1 flex h-16 w-16 items-center justify-center">
        <span className="absolute inset-0 rounded-2xl bg-primary-soft/70" />
        <span className="absolute inset-2 rounded-xl border border-line bg-surface" />
        <span className="relative text-primary">
          {icon ?? (
            <svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinejoin="round">
              <path d="M3 7l9-4 9 4-9 4-9-4zM3 7v10l9 4 9-4V7M12 11v10" />
            </svg>
          )}
        </span>
      </div>
      <h3 className="font-head text-lg font-bold text-ink">{title}</h3>
      {subtitle && <p className="max-w-sm text-sm text-muted">{subtitle}</p>}
      {action && <div className="mt-1.5">{action}</div>}
    </div>
  );
}
