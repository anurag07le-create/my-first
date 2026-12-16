'use client';

import { useMemo, useState } from 'react';
import { useParams, useRouter } from 'next/navigation';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Badge } from '@/components/ui/Badge';
import { ConfirmDialog, Dialog } from '@/components/ui/Dialog';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconDownload, IconChevronLeft, IconTrash, IconCheck, IconEdit } from '@/components/icons';
import { SupaImage } from '@/components/SupaImage';
import { useAuth } from '@/components/providers/AuthProvider';
import { isAdmin } from '@/lib/types';
import { BUCKETS } from '@/lib/db/storage';
import {
  useFabricTypes,
  useRawChallan,
  useRawChallanLines,
  useRawInward,
  useRawJobbers,
  useRawLots,
  useShopSettings,
} from '@/lib/hooks/data';
import { deleteChallan, updateChallan } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { dateDMY, numStr } from '@/lib/format';
import { SIZE_LABELS, fabricCatLabel } from '@/lib/shopTypes';
import { printChallan } from './_challanPrint';
import { ReceiveDialog } from './ReceiveDialog';

export default function ChallanDetailPage() {
  const t = useT();
  const toast = useToast();
  const router = useRouter();
  const params = useParams();
  const id = `${params?.id ?? ''}`;

  const chH = useRawChallan();
  const lineH = useRawChallanLines();
  const jobH = useRawJobbers();
  const inwH = useRawInward();
  const lotsH = useRawLots();
  const fabH = useFabricTypes();
  const { data: settings } = useShopSettings();

  const { profile } = useAuth();
  const admin = isAdmin(profile);
  const [receiving, setReceiving] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [busy, setBusy] = useState(false);
  const [editing, setEditing] = useState(false);
  const [ef, setEf] = useState({ challanNo: '', designNo: '', chDate: '', returnDate: '', jobberId: '', lengthInch: '', astar: '' });
  const ymd = (d: Date | null) => (d ? d.toISOString().slice(0, 10) : '');

  const challan = chH.data.find((c) => c.id === id) ?? null;
  const lines = useMemo(() => lineH.data.filter((l) => l.challanId === id), [lineH.data, id]);
  const lotsById = useMemo(() => Object.fromEntries(lotsH.data.map((l) => [l.id, l])), [lotsH.data]);
  const jobber = challan?.jobberId ? jobH.data.find((j) => j.id === challan.jobberId) ?? null : null;

  const firstLot = lines[0]?.rawLotId ? lotsById[lines[0].rawLotId] : null;
  const firstInward = firstLot ? inwH.data.find((i) => i.id === firstLot.inwardId) ?? null : null;
  const fabricName = firstInward?.fabricTypeId ? fabH.data.find((f) => f.id === firstInward.fabricTypeId)?.name ?? '' : '';

  const loading = chH.loading || lineH.loading;
  if (loading && !challan) return <LoadingView />;
  if (!challan) {
    return (
      <div className="pb-10">
        <PageHeader title={t('Challan')} back={<BackButton />} />
        <Card><p className="text-muted">{t('Challan not found.')}</p></Card>
      </div>
    );
  }

  const totalPcs = lines.reduce((a, l) => a + l.pieces, 0);
  const received = challan.recvDate != null;

  const doPrint = () =>
    printChallan({ settings, challan, jobber, lines, firstInward, fabricName, lotsById });

  const doDelete = async () => {
    setBusy(true);
    try {
      await deleteChallan(challan.id);
      toast.show(t('Challan deleted'));
      router.replace('/shop/challan');
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
      setBusy(false);
      setDeleting(false);
    }
  };

  const openEdit = () => {
    setEf({
      challanNo: challan.challanNo,
      designNo: challan.designNo,
      chDate: ymd(challan.chDate) || ymd(new Date()),
      returnDate: ymd(challan.returnDate),
      jobberId: challan.jobberId ?? '',
      lengthInch: challan.lengthInch != null ? String(challan.lengthInch) : '',
      astar: challan.astar,
    });
    setEditing(true);
  };
  const saveEdit = async () => {
    setBusy(true);
    try {
      await updateChallan(challan.id, {
        challanNo: ef.challanNo,
        designNo: ef.designNo,
        chDate: ef.chDate,
        returnDate: ef.returnDate || null,
        jobberId: ef.jobberId || null,
        lengthInch: ef.lengthInch.trim() ? parseFloat(ef.lengthInch) : null,
        astar: ef.astar,
      });
      toast.show(t('Challan updated'));
      setEditing(false);
      chH.reload();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="pb-10">
      <PageHeader
        title={`${t('Ch')}. ${challan.challanNo}`}
        subtitle={`${t('Design')} ${challan.designNo} · ${dateDMY(challan.chDate)}`}
        back={<BackButton />}
        actions={
          <>
            <Button variant="outline" icon={<IconDownload size={18} />} onClick={doPrint}>
              {t('Print challan')}
            </Button>
            {challan.jobType === 'outside' && !received && (
              <Button icon={<IconCheck size={18} />} onClick={() => setReceiving(true)}>
                {t('Receive goods')}
              </Button>
            )}
            {admin && (
              <Button variant="outline" icon={<IconEdit size={18} />} onClick={openEdit}>
                {t('Edit')}
              </Button>
            )}
          </>
        }
      />

      <div className="mb-5 flex flex-wrap items-center gap-2">
        <Badge tone={challan.jobType === 'factory' ? 'info' : 'accent'}>
          {challan.jobType === 'factory' ? t('Factory') : t('Outside job')}
        </Badge>
        {challan.factoryLotNo != null && <Badge tone="neutral">FL-{challan.factoryLotNo}</Badge>}
        {challan.jobType === 'factory' && challan.lotId && (
          challan.closed ? (
            <Badge tone="success">{t('Lot completed')}</Badge>
          ) : (
            <Badge tone="info">{t('Open — lot in progress')}</Badge>
          )
        )}
        {received && (
          <Badge tone={challan.closed ? 'success' : 'neutral'}>
            {t('Received')} · {dateDMY(challan.recvDate)}
            {challan.closed ? '' : ` · ${t('partial')}`}
          </Badge>
        )}
        {!challan.closed && !received && challan.jobType !== 'factory' && <Badge tone="neutral">{t('Open')}</Badge>}
        {jobber && <span className="text-sm text-muted">{jobber.name}</span>}
      </div>

      <div className="mb-5 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        <Info label={t('Cutting type')} value={challan.cuttingType || '—'} />
        <Info label={t('Top cut')} value={challan.topCut != null ? `${numStr(challan.topCut)} m/pc` : '—'} />
        <Info label={t('Bottom cut')} value={challan.bottomCut != null ? `${numStr(challan.bottomCut)} m/pc` : '—'} />
        <Info label={t('Astar')} value={challan.astar || '—'} />
        <Info label={t('Length (inch)')} value={challan.lengthInch != null ? numStr(challan.lengthInch) : '—'} />
        <Info label={t('Return date')} value={dateDMY(challan.returnDate) || '—'} />
        <Info label={t('Total pcs')} value={`${totalPcs}`} />
      </div>

      <SectionTitle>{t('Lines')}</SectionTitle>
      <Card className="overflow-x-auto" padding="p-0">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-line text-left text-xs text-muted">
              <th className="p-3">{t('Colour')}</th>
              <th className="p-3">{t('Category')}</th>
              {SIZE_LABELS.map((s) => (
                <th key={s} className="p-3 text-right">{s}</th>
              ))}
              <th className="p-3 text-right">{t('Pcs')}</th>
              <th className="p-3 text-right">{t('Used')}</th>
              {received && <th className="p-3 text-right">{t('Received')}</th>}
            </tr>
          </thead>
          <tbody>
            {lines.map((l) => (
              <tr key={l.id} className="border-b border-line last:border-0">
                <td className="p-3 font-semibold text-ink">{l.colour}</td>
                <td className="p-3 text-muted">{t(fabricCatLabel[l.cat])}</td>
                {l.sizes.map((s, i) => (
                  <td key={i} className="p-3 text-right text-ink-2">{s}</td>
                ))}
                <td className="p-3 text-right font-bold text-primary">{l.pieces}</td>
                <td className="p-3 text-right text-ink-2">{numStr(l.metresUsed)} m</td>
                {received && (
                  <td className="p-3 text-right text-ink-2">
                    {l.recvSizes ? l.recvSizes.reduce((a, b) => a + b, 0) : '—'}
                  </td>
                )}
              </tr>
            ))}
          </tbody>
        </table>
      </Card>

      {challan.recvNote && (
        <p className="mt-3 text-sm text-muted">
          {t('Receive note')}: {challan.recvNote}
        </p>
      )}

      {challan.photoUrl && (
        <div className="mt-6">
          <SectionTitle>{t('Photo')}</SectionTitle>
          <Card>
            <SupaImage bucket={BUCKETS.lot} path={challan.photoUrl} className="max-h-80 w-auto" fit="contain" />
          </Card>
        </div>
      )}

      {admin && (
        <div className="mt-6">
          <Button variant="ghost" size="sm" icon={<IconTrash size={16} />} className="text-danger" onClick={() => setDeleting(true)}>
            {t('Delete challan')}
          </Button>
        </div>
      )}

      <Dialog
        open={editing}
        onClose={busy ? () => {} : () => setEditing(false)}
        title={t('Edit challan')}
        footer={
          <div className="flex justify-end gap-2">
            <Button variant="outline" onClick={() => setEditing(false)} disabled={busy}>
              {t('Cancel')}
            </Button>
            <Button onClick={saveEdit} busy={busy}>
              {t('Save')}
            </Button>
          </div>
        }
      >
        <div className="space-y-4">
          <div className="grid gap-4 sm:grid-cols-2">
            <Input label={t('Challan number')} value={ef.challanNo} onChange={(e) => setEf({ ...ef, challanNo: e.target.value })} />
            <Input label={t('Design number')} value={ef.designNo} onChange={(e) => setEf({ ...ef, designNo: e.target.value })} />
            <Input label={t('Date')} type="date" value={ef.chDate} onChange={(e) => setEf({ ...ef, chDate: e.target.value })} />
            <Input label={t('Return date')} type="date" value={ef.returnDate} onChange={(e) => setEf({ ...ef, returnDate: e.target.value })} />
          </div>
          <Select
            label={challan.jobType === 'factory' ? t('Cutting master') : t("Jobber's name")}
            value={ef.jobberId}
            onChange={(e) => setEf({ ...ef, jobberId: e.target.value })}
            placeholder={t('Select name')}
            options={jobH.data.map((j) => ({ value: j.id, label: j.name }))}
          />
          <div className="grid gap-4 sm:grid-cols-2">
            <Input label={t('Length in inches (optional)')} value={ef.lengthInch} onChange={(e) => setEf({ ...ef, lengthInch: e.target.value })} />
            <Input label={t('Astar (optional)')} value={ef.astar} onChange={(e) => setEf({ ...ef, astar: e.target.value })} />
          </div>
        </div>
      </Dialog>

      <ReceiveDialog
        open={receiving}
        onClose={() => setReceiving(false)}
        challan={challan}
        lines={lines}
        onSaved={() => setReceiving(false)}
      />

      <ConfirmDialog
        open={deleting}
        onClose={() => setDeleting(false)}
        onConfirm={doDelete}
        title={t('Delete this challan?')}
        message={t('This also removes its cutting lines. Cannot be undone.')}
        confirmLabel={t('Delete')}
        danger
        busy={busy}
      />
    </div>
  );
}

function BackButton() {
  const router = useRouter();
  const t = useT();
  return (
    <button
      onClick={() => router.push('/shop/challan')}
      aria-label={t('Back')}
      className="inline-flex h-10 w-10 items-center justify-center rounded-md text-ink-2 transition hover:bg-surface-2 hover:text-ink"
    >
      <IconChevronLeft size={20} />
    </button>
  );
}

function Info({ label, value }: { label: string; value: string }) {
  return (
    <div className="rounded-lg border border-line bg-surface p-3">
      <div className="overline">{label}</div>
      <div className="mt-1 font-head text-base font-bold text-ink">{value}</div>
    </div>
  );
}
