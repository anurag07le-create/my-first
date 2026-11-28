'use client';

import { useEffect, useState } from 'react';
import { useT } from '@/lib/i18n/context';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { PhotoField } from '@/components/PhotoField';
import { useToast } from '@/components/ui/Toast';
import { recordReceived } from '@/lib/db/lots';
import { uploadFile, BUCKETS, newUuid } from '@/lib/db/storage';
import type { LotLine } from '@/lib/types';

interface JobLike {
  line: LotLine;
  label: string;
}

/** Worker submits received pieces (+reason if fewer, + mandatory work photo) for admin approval. */
export function ReceiveDialog({
  job,
  max,
  onClose,
  onDone,
}: {
  job: JobLike | null;
  max: number;
  onClose: () => void;
  onDone: () => void;
}) {
  const t = useT();
  const toast = useToast();
  const [qty, setQty] = useState('');
  const [reason, setReason] = useState('');
  const [photo, setPhoto] = useState<Blob | null>(null);
  const [err, setErr] = useState<string | null>(null);
  const [photoErr, setPhotoErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (job) {
      setQty(String(max));
      setReason('');
      setPhoto(null);
      setErr(null);
      setPhotoErr(null);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [job?.line.id]);

  if (!job) return null;
  const n = qty.trim() === '' ? NaN : parseInt(qty, 10);
  const short = !Number.isNaN(n) && n < max;

  const submit = async () => {
    if (Number.isNaN(n) || n < 0 || n > max) {
      setErr(`0 - ${max}`);
      return;
    }
    if (n < max && reason.trim() === '') {
      setErr(t('Please give a reason for the missing pieces'));
      return;
    }
    if (!photo) {
      setPhotoErr(t('Please add a photo of the work'));
      return;
    }
    setBusy(true);
    try {
      const path = await uploadFile(BUCKETS.lot, photo, `${job.line.lotId}/${newUuid()}.jpg`);
      await recordReceived(job.line, n, n < max ? reason.trim() : null, job.label, path);
      toast.show(t('Submitted for approval'));
      onDone();
      onClose();
    } catch (e: any) {
      toast.show(e?.message ?? String(e), { error: true });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Dialog
      open
      onClose={busy ? () => {} : onClose}
      title={job.label}
      footer={
        <div className="grid grid-cols-2 gap-3">
          <Button variant="outline" size="lg" onClick={onClose} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button size="lg" busy={busy} onClick={submit}>
            {t('Save')}
          </Button>
        </div>
      }
    >
      <div className="flex flex-col gap-4">
        <Input
          label={`${t('Pieces received')} (max ${max})`}
          inputMode="numeric"
          value={qty}
          autoFocus
          className="text-2xl font-bold"
          onChange={(e) => {
            setQty(e.target.value.replace(/\D/g, ''));
            setErr(null);
          }}
          error={err}
        />
        {short && (
          <Input
            label={t('Reason for fewer pieces')}
            value={reason}
            onChange={(e) => {
              setReason(e.target.value);
              setErr(null);
            }}
          />
        )}
        <PhotoField
          label={t('Photo of the work')}
          required
          error={photoErr}
          onPicked={(b) => {
            setPhoto(b);
            setPhotoErr(null);
          }}
        />
      </div>
    </Dialog>
  );
}
