'use client';

import { cn } from '@/lib/cn';
import { SupaImage } from '@/components/SupaImage';
import { BUCKETS } from '@/lib/db/storage';

const PALETTE = [
  'bg-primary-soft text-primary',
  'bg-info-soft text-info',
  'bg-success-soft text-success',
  'bg-warning-soft text-warning',
];

function hash(s: string) {
  let h = 0;
  for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) | 0;
  return Math.abs(h);
}

/** Circular worker photo (private bucket) with tinted initials fallback. */
export function Avatar({
  path,
  name,
  size = 40,
  ring,
  className,
}: {
  path?: string | null;
  name?: string;
  size?: number;
  ring?: boolean;
  className?: string;
}) {
  const initials = (name ?? '')
    .split(' ')
    .filter(Boolean)
    .slice(0, 2)
    .map((s) => s[0]?.toUpperCase())
    .join('');

  const wrap = ring ? 'ring-2 ring-surface shadow-sm' : '';

  if (path) {
    return (
      <SupaImage
        bucket={BUCKETS.worker}
        path={path}
        width={size}
        height={size}
        rounded="rounded-full"
        className={cn(wrap, className)}
      />
    );
  }
  return (
    <div
      className={cn('flex items-center justify-center rounded-full font-head font-bold', PALETTE[hash(name ?? '') % PALETTE.length], wrap, className)}
      style={{ width: size, height: size, fontSize: size * 0.38 }}
      role="img"
      aria-label={name || undefined}
    >
      {initials || '?'}
    </div>
  );
}
