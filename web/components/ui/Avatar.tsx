'use client';

import { cn } from '@/lib/cn';
import { SupaImage } from '@/components/SupaImage';
import { BUCKETS } from '@/lib/db/storage';

/** Circular worker photo (private bucket) with initials fallback. */
export function Avatar({
  path,
  name,
  size = 40,
  className,
}: {
  path?: string | null;
  name?: string;
  size?: number;
  className?: string;
}) {
  const initials = (name ?? '')
    .split(' ')
    .filter(Boolean)
    .slice(0, 2)
    .map((s) => s[0]?.toUpperCase())
    .join('');

  if (path) {
    return (
      <SupaImage
        bucket={BUCKETS.worker}
        path={path}
        width={size}
        height={size}
        rounded="rounded-full"
        className={className}
      />
    );
  }
  return (
    <div
      className={cn('flex items-center justify-center rounded-full bg-primary/15 font-head font-bold text-primary', className)}
      style={{ width: size, height: size, fontSize: size * 0.4 }}
    >
      {initials || '?'}
    </div>
  );
}
