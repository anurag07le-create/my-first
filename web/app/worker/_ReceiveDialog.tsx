'use client';

import { useEffect, useState } from 'react';
import { useT } from '@/lib/i18n/context';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { useToast } from '@/components/ui/Toast';
import { recordReceived, ensureMyWorker } from '@/lib/db/lots';
import type { LotLine } from '@/lib/types';

interface JobLike {
  line: LotLine;
  label: string;
}

/**
 * Enter-pieces sheet (qty + reason if it differs from expected). No work photo (matches the mobile
 * app). Two modes:
 *  - default: a WORKER submits for approval — stamped as the stage's worker via
 *    ensure_my_worker so Pay credits them (legacy path, kept for reuse).
 *  - `onSave` given: the caller records the pieces itself (e.g. a MANAGER calling
 *    managerReceive on the assigned worker's behalf). `savedMessage` toasts on OK.
 */
export function ReceiveDialog({
  job,
  max,
  onClose,
  onDone,
  onSave,
  savedMessage,
}: {
  job: JobLike | null;
  max: number;
  onClose: () => void;
  onDone: () => void;
  onSave?: (qty: number, reason: string | null) => Promise<void>;
  savedMessage?: string;
}) {
  const t = useT();
  const toast = useToast();
  const [qty, setQty] = useState('');
  const [reason, setReason] = useState('');
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (job) {
      setQty(String(max));
      setReason('');
      setErr(null);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [job?.line.id]);

  if (!job) return null;
  const n = qty.trim() === '' ? NaN : parseInt(qty, 10);
  const differs = !Number.isNaN(n) && n !== max;

  const submit = async () => {
    if (Number.isNaN(n) || n < 0) {
      setErr(t('Enter the pieces received'));
      return;
    }
    if (n !== max && reason.trim() === '') {
      setErr(t(n < max ? 'Please give a reason for the missing pieces' : 'Please give a reason for the extra pieces'));
      return;
    }
    setBusy(true);
    try {
      const r = n !== max ? reason.trim() : null;
      if (onSave) {
        await onSave(n, r);
        toast.show(t(savedMessage ?? 'Received'));
      } else {
        const wid = await ensureMyWorker();
        await recordReceived(job.line, n, r, job.label, '', wid);
        toast.show(t('Submitted for approval'));
      }
      onDone();
      onClose();
    } catch (e: any) {
      setErr(e?.message ?? String(e));
    } finally {
      setBusy(false);
    }
  };

  return (
    <Dialog
      open
      onClose={busy ? () => {} : onClose}
      title={job.label}
      size="sm"
      footer={
        <div className="grid grid-cols-2 gap-3">
          <Button variant="secondary" size="lg" onClick={onClose} disabled={busy}>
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
          label={`${t('Pieces received')} (${t('expected')} ${max})`}
          inputMode="numeric"
          value={qty}
          autoFocus
          className="text-2xl font-bold num"
          onChange={(e) => {
            setQty(e.target.value.replace(/\D/g, ''));
            setErr(null);
          }}
          error={err}
        />
        {differs && (
          <Input
            label={t(n < max ? 'Reason for fewer pieces' : 'Reason for extra pieces')}
            value={reason}
            onChange={(e) => {
              setReason(e.target.value);
              setErr(null);
            }}
          />
        )}
      </div>
    </Dialog>
  );
}
