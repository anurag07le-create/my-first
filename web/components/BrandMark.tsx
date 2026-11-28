'use client';

import { cn } from '@/lib/cn';

/** The "My First" app logo (the real mobile app icon), rounded. */
export function BrandMark({ size = 36, className, ring = true }: { size?: number; className?: string; ring?: boolean }) {
  return (
    <span
      className={cn('relative inline-flex shrink-0 overflow-hidden', className)}
      style={{ width: size, height: size, borderRadius: size * 0.28 }}
    >
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        src="/icons/app-icon.png"
        alt="My First"
        width={size}
        height={size}
        className="h-full w-full object-cover"
        draggable={false}
      />
      {ring && (
        <span
          className="pointer-events-none absolute inset-0 ring-1 ring-inset ring-black/10"
          style={{ borderRadius: size * 0.28 }}
        />
      )}
    </span>
  );
}
