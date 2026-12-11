'use client';

import { useEffect, useMemo, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Dialog } from '@/components/ui/Dialog';
import { Input } from '@/components/ui/Input';
import { ChipGroup } from '@/components/ui/Segmented';
import { SectionTitle } from '@/components/ui/Card';
import { LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { Avatar } from '@/components/ui/Avatar';
import { PhotoField } from '@/components/PhotoField';
import { useT } from '@/lib/i18n/context';
import { useWorkerPrivate } from '@/lib/hooks/data';
import { upsertWorker } from '@/lib/db/workers';
import { newUuid, uploadFile, BUCKETS } from '@/lib/db/storage';
import { workshopId } from '@/lib/db/workshop';
import { WORK_TYPES, workTypeLabel, type Worker, type WorkerPrivate, type WorkType } from '@/lib/types';

const RATE_DEPTS: [string, string][] = [
  ['cut', 'Cut'],
  ['stitch', 'Stitch'],
  ['trim', 'Trim'],
  ['iron', 'Iron'],
];
const RATE_GARMENTS: [string, string][] = [
  ['top', 'Top'],
  ['pant', 'Pant'],
];
const RATE_KEYS = RATE_DEPTS.flatMap(([d]) => RATE_GARMENTS.map(([g]) => `${d}_${g}`));

const digits = (s: string) => s.replace(/\D/g, '');
const maskAadhaar = (d: string) => (d.length === 12 ? `XXXX XXXX ${d.slice(8)}` : d);
const rateText = (v: number) => (v > 0 ? String(v) : '');

/** Add / edit a worker (ports worker_form_screen.dart) in a modal / bottom sheet. */
export function WorkerFormDialog({
  open,
  onClose,
  worker,
}: {
  open: boolean;
  onClose: () => void;
  worker: Worker | null; // null = add
}) {
  if (!open) return null;
  return <FormBody key={worker?.id ?? 'new'} onClose={onClose} worker={worker} />;
}

function FormBody({ onClose, worker }: { onClose: () => void; worker: Worker | null }) {
  const t = useT();
  const toast = useToast();
  const isEdit = !!worker;
  const priv = useWorkerPrivate(worker?.id);

  const [name, setName] = useState(worker?.fullName ?? '');
  const [mobile, setMobile] = useState(worker?.mobile ?? '');
  const [alt, setAlt] = useState(worker?.alterNo ?? '');
  const [aadhaar, setAadhaar] = useState('');
  const [types, setTypes] = useState<WorkType[]>(worker?.types ?? []);
  const [rates, setRates] = useState<Record<string, string>>({});
  const [photo, setPhoto] = useState<{ blob: Blob; preview: string } | null>(null);
  const [showRates, setShowRates] = useState(false);
  const [submitted, setSubmitted] = useState(false);
  const [busy, setBusy] = useState(false);
  const [prefilled, setPrefilled] = useState(!isEdit);

  // Prefill private details once loaded (edit only).
  useEffect(() => {
    if (!isEdit || prefilled || priv.loading) return;
    const p = priv.data;
    if (p) {
      setAadhaar(digits(p.aadhaar ?? ''));
      const r: Record<string, string> = {};
      for (const [k, v] of Object.entries(p.rates ?? {})) if (RATE_KEYS.includes(k)) r[k] = rateText(Number(v));
      setRates(r);
      if (Object.values(r).some(Boolean)) setShowRates(true);
    }
    setPrefilled(true);
  }, [isEdit, prefilled, priv.loading, priv.data]);

  const needsPrivate = types.some((x) => x !== 'cut');
  const aad = digits(aadhaar);

  const errors = useMemo(
    () => ({
      photo: !isEdit && !photo ? t('A photo is required') : null,
      name: !name.trim() ? t('Enter a name') : null,
      mobile: digits(mobile).length < 7 ? t('Enter a valid mobile number') : null,
      types: types.length === 0 ? t('Select at least one work type') : null,
      aadhaar: needsPrivate && aad.length > 0 && aad.length !== 12 ? t('Aadhaar must be 12 digits') : null,
    }),
    [isEdit, photo, name, mobile, types, needsPrivate, aad, t],
  );
  const show = (k: keyof typeof errors) => (submitted ? errors[k] : null);

  const toggleType = (v: string) =>
    setTypes((cur) => {
      const x = v as WorkType;
      const next = cur.includes(x) ? cur.filter((c) => c !== x) : [...cur, x];
      return WORK_TYPES.filter((w) => next.includes(w));
    });

  const save = async () => {
    setSubmitted(true);
    if (Object.values(errors).some(Boolean)) return;
    setBusy(true);
    try {
      const id = worker?.id ?? newUuid();
      let photoPath = worker?.photoUrl ?? '';
      if (photo) photoPath = await uploadFile(BUCKETS.worker, photo.blob, `workers/${id}.jpg`);

      const w: Worker = worker
        ? {
            ...worker,
            fullName: name.trim(),
            mobile: mobile.trim(),
            photoUrl: photoPath,
            types,
            alterNo: alt.trim() || null,
          }
        : {
            id,
            workshopId: await workshopId(),
            userId: null,
            fullName: name.trim(),
            mobile: mobile.trim(),
            photoUrl: photoPath,
            types,
            email: null,
            isActive: true,
            alterNo: alt.trim() || null,
          };

      const r: Record<string, number> = {};
      for (const [k, v] of Object.entries(rates)) {
        const n = parseFloat(v.trim().replace(',', '.'));
        if (!isNaN(n) && n > 0) r[k] = n;
      }
      const p: WorkerPrivate = {
        workerId: id,
        altMobile: null,
        aadhaar: needsPrivate && aad ? aad : null,
        rates: r,
      };
      await upsertWorker(w, p);
      toast.show(`${t('Saved')}: ${w.fullName}`);
      onClose();
    } catch (e: any) {
      toast.show(`${t('Could not save')}: ${e?.message ?? e}`, { error: true });
      setBusy(false);
    }
  };

  return (
    <Dialog
      open
      onClose={busy ? () => {} : onClose}
      size="lg"
      title={isEdit ? t('Edit person') : t('Add person')}
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onClose} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button onClick={save} busy={busy}>
            {isEdit ? t('Save changes') : t('Add person')}
          </Button>
        </div>
      }
    >
      {!prefilled ? (
        <LoadingView />
      ) : (
        <div className="flex flex-col gap-4">
          <div className="grid gap-4 sm:grid-cols-[160px_1fr]">
            <div>
              {isEdit && worker?.photoUrl && !photo && (
                <div className="mb-2 flex items-center gap-3">
                  <Avatar path={worker.photoUrl} name={worker.fullName} size={48} />
                  <span className="text-xs text-muted">{t('Current photo')}</span>
                </div>
              )}
              <PhotoField
                label={isEdit ? t('Replace photo (optional)') : t('Worker photo')}
                required={!isEdit}
                error={show('photo')}
                onPicked={(blob, preview) => setPhoto({ blob, preview })}
              />
            </div>
            <div className="flex flex-col gap-4">
              <Input
                label={t('Name *')}
                value={name}
                onChange={(e) => setName(e.target.value)}
                error={show('name')}
                autoComplete="off"
              />
              <Input
                label={t('Mobile number *')}
                type="tel"
                inputMode="tel"
                value={mobile}
                onChange={(e) => setMobile(e.target.value)}
                error={show('mobile')}
              />
              <Input
                label={t('Alter number')}
                hint={t('Unique ID to identify this worker')}
                value={alt}
                onChange={(e) => setAlt(e.target.value.toUpperCase())}
              />
            </div>
          </div>

          <div>
            <SectionTitle>{t('Work types *')}</SectionTitle>
            <ChipGroup
              selected={types}
              onToggle={toggleType}
              options={WORK_TYPES.map((w) => ({ value: w, label: t(workTypeLabel[w]) }))}
            />
            {show('types') && <p className="mt-1 text-sm font-medium text-danger">{show('types')}</p>}
          </div>

          {needsPrivate && (
            <div>
              <SectionTitle>{t('Private details')}</SectionTitle>
              <Input
                label={t('Aadhaar (12 digits)')}
                inputMode="numeric"
                maxLength={12}
                value={aadhaar}
                onChange={(e) => setAadhaar(digits(e.target.value).slice(0, 12))}
                error={show('aadhaar')}
                hint={aad.length === 12 ? maskAadhaar(aad) : undefined}
              />
            </div>
          )}

          {types.length > 0 && (
            <div className="rounded-lg border border-line">
              <button
                type="button"
                onClick={() => setShowRates((s) => !s)}
                className="flex w-full items-center justify-between px-4 py-3 text-left font-head font-bold text-ink"
                aria-expanded={showRates}
              >
                {t('Custom rates (optional)')}
                <span className={`text-muted transition ${showRates ? 'rotate-180' : ''}`}>
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none">
                    <path d="M6 9l6 6 6-6" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
                  </svg>
                </span>
              </button>
              {showRates && (
                <div className="border-t border-line px-4 pb-4 pt-3">
                  <p className="mb-3 text-sm text-muted">{t('Leave blank to use the normal lot rate.')}</p>
                  <div className="grid grid-cols-2 gap-3">
                    {RATE_DEPTS.flatMap(([d, dl]) =>
                      RATE_GARMENTS.map(([g, gl]) => {
                        const k = `${d}_${g}`;
                        return (
                          <Input
                            key={k}
                            label={`${t(dl)} - ${t(gl)}`}
                            inputMode="decimal"
                            placeholder="₹"
                            value={rates[k] ?? ''}
                            onChange={(e) =>
                              setRates((cur) => ({ ...cur, [k]: e.target.value.replace(/[^0-9.]/g, '') }))
                            }
                          />
                        );
                      }),
                    )}
                  </div>
                </div>
              )}
            </div>
          )}
        </div>
      )}
    </Dialog>
  );
}
