'use client';

import { useRef, useState } from 'react';
import imageCompression from 'browser-image-compression';
import { cn } from '@/lib/cn';
import { Spinner } from '@/components/ui/Spinner';

/**
 * Pick/capture a photo, compress it client-side, and hand the resulting Blob to
 * the parent to upload. Mirrors the Flutter PhotoField (mandatory work photos).
 */
export function PhotoField({
  label,
  onPicked,
  previewUrl,
  required,
  error,
  className,
}: {
  label?: string;
  onPicked: (blob: Blob, previewDataUrl: string) => void;
  previewUrl?: string | null;
  required?: boolean;
  error?: string | null;
  className?: string;
}) {
  const inputRef = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [localPreview, setLocalPreview] = useState<string | null>(null);

  const pick = async (file: File) => {
    setBusy(true);
    try {
      const compressed = await imageCompression(file, {
        maxSizeMB: 0.4,
        maxWidthOrHeight: 1280,
        useWebWorker: true,
        initialQuality: 0.65,
      });
      const dataUrl = await imageCompression.getDataUrlFromFile(compressed);
      setLocalPreview(dataUrl);
      onPicked(compressed, dataUrl);
    } catch {
      // Fall back to the raw file if compression fails.
      try {
        const dataUrl = await imageCompression.getDataUrlFromFile(file);
        setLocalPreview(dataUrl);
        onPicked(file, dataUrl);
      } catch {
        /* ignore — user can retry */
      }
    } finally {
      setBusy(false);
    }
  };

  const preview = localPreview ?? previewUrl ?? null;

  return (
    <div className={className}>
      {label && (
        <span className="mb-1.5 block text-sm font-semibold text-ink">
          {label} {required && <span className="text-danger">*</span>}
        </span>
      )}
      <button
        type="button"
        onClick={() => inputRef.current?.click()}
        className={cn(
          'relative flex h-40 w-full items-center justify-center overflow-hidden rounded-lg border-2 border-dashed transition',
          error ? 'border-danger' : 'border-line hover:border-primary',
          preview ? 'border-solid' : 'bg-field',
        )}
      >
        {busy ? (
          <Spinner size={28} className="text-primary" />
        ) : preview ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={preview} alt="" className="h-full w-full object-cover" />
        ) : (
          <span className="flex flex-col items-center gap-1 text-muted">
            <svg width="30" height="30" viewBox="0 0 24 24" fill="none">
              <path d="M12 5v14M5 12h14" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
            </svg>
            <span className="text-sm font-medium">Add photo</span>
          </span>
        )}
      </button>
      <input
        ref={inputRef}
        type="file"
        accept="image/*"
        className="hidden"
        onChange={(e) => {
          const f = e.target.files?.[0];
          if (f) pick(f);
          e.target.value = '';
        }}
      />
      {error && <p className="mt-1 text-sm font-medium text-danger">{error}</p>}
    </div>
  );
}
