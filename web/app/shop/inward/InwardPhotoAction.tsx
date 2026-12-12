'use client';

import { useRef, useState } from 'react';
import imageCompression from 'browser-image-compression';
import { Spinner } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { updateInwardPhoto } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';

/**
 * Per-inward "Add photo" / "Change photo" control: picks an image, compresses it
 * client-side, uploads to the 'raw-photos' bucket and points raw_inward.photo_url
 * at it — so a picture can be attached or replaced after the inward was created.
 * Mirrors the Flutter Shop inward photo action.
 */
export function InwardPhotoAction({ inwardId, hasPhoto }: { inwardId: string; hasPhoto: boolean }) {
  const t = useT();
  const toast = useToast();
  const inputRef = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);

  const pick = async (file: File) => {
    setBusy(true);
    try {
      let blob: Blob = file;
      try {
        blob = await imageCompression(file, { maxSizeMB: 0.6, maxWidthOrHeight: 1600, useWebWorker: true });
      } catch {
        /* fall back to the raw file if compression fails */
      }
      await updateInwardPhoto(inwardId, blob);
      toast.show(t('Photo updated'));
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <button
        type="button"
        onClick={() => inputRef.current?.click()}
        disabled={busy}
        className="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline disabled:opacity-60"
      >
        {busy ? (
          <Spinner size={14} />
        ) : (
          <svg width="14" height="14" viewBox="0 0 24 24" fill="none">
            <path d="M12 5v14M5 12h14" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
          </svg>
        )}
        {hasPhoto ? t('Change photo') : t('Add photo')}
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
    </>
  );
}
