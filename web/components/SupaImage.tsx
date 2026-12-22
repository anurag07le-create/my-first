'use client';

import { useEffect, useState } from 'react';
import { cn } from '@/lib/cn';
import { signedUrl } from '@/lib/db/storage';

const cache = new Map<string, string>();

/**
 * Shows an image stored in a private Supabase bucket by resolving a signed URL
 * once per (bucket, path). Click to view full-screen. Ported from SupaImage.
 */
export function SupaImage({
  bucket,
  path,
  width,
  height,
  className,
  rounded = 'rounded-md',
  fit = 'cover',
  zoomable = true,
}: {
  bucket: string;
  path: string;
  width?: number;
  height?: number;
  className?: string;
  rounded?: string;
  fit?: 'cover' | 'contain';
  zoomable?: boolean;
}) {
  const key = path ? `${bucket}/${path}` : '';
  // Track which (bucket/path) the resolved URL belongs to, so a reused component
  // (e.g. a scrolled/re-sorted table row) never shows a previous row's image.
  const [resolved, setResolved] = useState<{ key: string; url: string } | null>(() => {
    const u = key ? cache.get(key) : undefined;
    return u ? { key, url: u } : null;
  });
  const [full, setFull] = useState(false);

  useEffect(() => {
    if (!key) {
      setResolved(null);
      return;
    }
    const cached = cache.get(key);
    if (cached) {
      setResolved({ key, url: cached });
      return;
    }
    let alive = true;
    signedUrl(bucket, path)
      .then((u) => {
        cache.set(key, u);
        if (alive) setResolved({ key, url: u });
      })
      .catch(() => {});
    return () => {
      alive = false;
    };
  }, [bucket, path, key]);

  // Only use the URL when it matches the current path — never a stale one.
  const url = resolved && resolved.key === key ? resolved.url : null;

  const placeholder = (
    <div
      className={cn('flex items-center justify-center bg-surface-2 text-muted', rounded, className)}
      style={{ width, height }}
    >
      <svg width="24" height="24" viewBox="0 0 24 24" fill="none">
        <rect x="3" y="4" width="18" height="16" rx="2" stroke="currentColor" strokeWidth="1.5" />
        <circle cx="8.5" cy="9.5" r="1.5" fill="currentColor" />
        <path d="M5 18l5-5 3 3 2-2 4 4" stroke="currentColor" strokeWidth="1.5" strokeLinejoin="round" />
      </svg>
    </div>
  );

  if (!path || !url) return placeholder;

  return (
    <>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        src={url}
        alt=""
        width={width}
        height={height}
        onClick={zoomable ? () => setFull(true) : undefined}
        className={cn(rounded, zoomable && 'cursor-zoom-in', className)}
        style={{ width, height, objectFit: fit }}
      />
      {full && (
        <div
          className="fixed inset-0 z-[120] flex items-center justify-center bg-black/90 p-6"
          onClick={() => setFull(false)}
        >
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={url} alt="" className="max-h-full max-w-full object-contain" />
          <button className="absolute right-4 top-4 text-white/80 hover:text-white" aria-label="Close">
            <svg width="28" height="28" viewBox="0 0 24 24" fill="none">
              <path d="M6 6l12 12M18 6L6 18" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
            </svg>
          </button>
        </div>
      )}
    </>
  );
}
