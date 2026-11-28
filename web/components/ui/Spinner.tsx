'use client';

import { cn } from '@/lib/cn';
import { useT } from '@/lib/i18n/context';
import { Button } from '@/components/ui/Button';

export function Spinner({ size = 24, className }: { size?: number; className?: string }) {
  const t = useT();
  return (
    <svg
      role="img"
      className={cn('animate-spin', className)}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      aria-label={t('Loading')}
    >
      <circle cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="3" opacity="0.25" />
      <path d="M22 12a10 10 0 0 1-10 10" stroke="currentColor" strokeWidth="3" strokeLinecap="round" />
    </svg>
  );
}

export function LoadingView({ className }: { className?: string }) {
  return (
    <div role="status" aria-live="polite" className={cn('flex items-center justify-center py-16 text-primary', className)}>
      <Spinner size={32} />
    </div>
  );
}

export function ErrorView({ message, onRetry }: { message: string; onRetry?: () => void }) {
  const t = useT();
  return (
    <div className="flex flex-col items-center justify-center gap-3 py-16 px-6 text-center">
      <svg width="40" height="40" viewBox="0 0 24 24" fill="none" className="text-danger">
        <circle cx="12" cy="12" r="9" stroke="currentColor" strokeWidth="2" />
        <path d="M12 7v6M12 16.5v.5" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
      </svg>
      <p className="text-ink max-w-sm">{message}</p>
      {onRetry && (
        <Button variant="outline" size="sm" onClick={onRetry}>
          {t('Try again')}
        </Button>
      )}
    </div>
  );
}
