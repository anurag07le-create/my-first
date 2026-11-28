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
    <div className={cn('flex flex-col items-center justify-center gap-3 py-16 px-6 text-center', className)}>
      <div className="text-muted/60">
        {icon ?? (
          <svg width="48" height="48" viewBox="0 0 24 24" fill="none">
            <path
              d="M3 7l9-4 9 4-9 4-9-4zM3 7v10l9 4 9-4V7M3 12l9 4 9-4"
              stroke="currentColor"
              strokeWidth="1.5"
              strokeLinejoin="round"
            />
          </svg>
        )}
      </div>
      <h3 className="font-head text-lg font-bold text-ink">{title}</h3>
      {subtitle && <p className="max-w-sm text-sm text-muted">{subtitle}</p>}
      {action && <div className="mt-1">{action}</div>}
    </div>
  );
}
