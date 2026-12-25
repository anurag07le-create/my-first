'use client';

import { useMemo, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Dialog } from '@/components/ui/Dialog';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { SupaImage } from '@/components/SupaImage';
import { useToast } from '@/components/ui/Toast';
import { IconPlus, IconDownload, IconTrash, IconEdit } from '@/components/icons';
import { useFabricTypes, useRawInward, useRawLots } from '@/lib/hooks/data';
import { useAuth } from '@/components/providers/AuthProvider';
import { canDeleteShop, isAdmin, readOnly } from '@/lib/types';
import { useT } from '@/lib/i18n/context';
import { dateDMY, numStr } from '@/lib/format';
import { fabricCatLabel, round2, type RawInward } from '@/lib/shopTypes';
import { RAW_PHOTOS_BUCKET, deleteInward, updateInward } from '@/lib/db/shop';

/** A Date -> yyyy-mm-dd string for <input type="date"> (dates are stored UTC-midnight). */
const ymd = (d: Date | null) => (d ? d.toISOString().slice(0, 10) : '');
import { NewInwardDialog } from './NewInwardDialog';
import { InwardPhotoAction } from './InwardPhotoAction';
import { DeletedInwards } from '../RecentlyDeleted';

export default function InwardPage() {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const admin = isAdmin(profile);
  const ro = readOnly(profile);
  const canDelete = canDeleteShop(profile);
  const inwH = useRawInward();
  const lotsH = useRawLots();
  const fabH = useFabricTypes();
  const [open, setOpen] = useState(false);
  const [editing, setEditing] = useState<RawInward | null>(null);
  const [ef, setEf] = useState({ party: '', challan: '', bill: '', inwDate: '', billDate: '' });
  const [editBusy, setEditBusy] = useState(false);

  const openEdit = (inw: RawInward) => {
    setEf({
      party: inw.party,
      challan: inw.partyChallanNo,
      bill: inw.partyBillNo,
      inwDate: ymd(inw.inwDate) || ymd(new Date()),
      billDate: ymd(inw.billDate),
    });
    setEditing(inw);
  };
  const saveEdit = async () => {
    if (!editing) return;
    setEditBusy(true);
    try {
      await updateInward(editing.id, {
        inwDate: ef.inwDate,
        party: ef.party,
        partyChallanNo: ef.challan,
        partyBillNo: ef.bill,
        billDate: ef.billDate || null,
      });
      toast.show(t('Stock inward updated'));
      setEditing(null);
      inwH.reload();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setEditBusy(false);
    }
  };

  const del = async (id: string) => {
    if (!window.confirm(t('Delete this stock inward? You can restore it for 7 days.'))) return;
    try {
      await deleteInward(id);
      toast.show(t('Stock inward deleted'));
      inwH.reload();
      lotsH.reload();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    }
  };

  const fabMap = useMemo(() => Object.fromEntries(fabH.data.map((f) => [f.id, f])), [fabH.data]);
  const lotsByInward = useMemo(() => {
    const m: Record<string, typeof lotsH.data> = {};
    for (const l of lotsH.data) (m[l.inwardId] ??= []).push(l);
    return m;
  }, [lotsH.data]);

  const loading = inwH.loading || lotsH.loading || fabH.loading;

  return (
    <div className="pb-10">
      <PageHeader
        title={t('Stock inward')}
        subtitle={t('Cloth received from parties.')}
        actions={
          ro ? undefined : (
            <Button icon={<IconPlus size={18} />} onClick={() => setOpen(true)}>
              {t('New inward')}
            </Button>
          )
        }
      />

      {loading && inwH.data.length === 0 ? (
        <LoadingView />
      ) : inwH.error ? (
        <ErrorView message={inwH.error} onRetry={inwH.reload} />
      ) : inwH.data.length === 0 ? (
        <Card>
          <EmptyState
            icon={<IconDownload size={48} />}
            title={t('No stock inward yet')}
            subtitle={t('Record cloth received from a party.')}
            action={
              <Button icon={<IconPlus size={18} />} onClick={() => setOpen(true)}>
                {t('New inward')}
              </Button>
            }
          />
        </Card>
      ) : (
        <div className="grid gap-3 lg:grid-cols-2">
          {inwH.data.map((inw) => {
            const lots = lotsByInward[inw.id] ?? [];
            const fab = inw.fabricTypeId ? fabMap[inw.fabricTypeId] : null;
            const total = round2(lots.reduce((a, l) => a + l.metres, 0));
            return (
              <Card key={inw.id} className="flex gap-3">
                {inw.photoUrl && (
                  <SupaImage bucket={RAW_PHOTOS_BUCKET} path={inw.photoUrl} width={64} height={64} className="shrink-0" />
                )}
                <div className="min-w-0 flex-1">
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <p className="truncate font-bold text-ink">{inw.party || t('Party')}</p>
                      <p className="text-sm text-muted">
                        {fab ? `${fab.name} · ${t(fabricCatLabel[fab.cat])}` : ''}
                      </p>
                    </div>
                    <span className="shrink-0 text-sm text-muted">{dateDMY(inw.inwDate)}</span>
                  </div>
                  {(inw.partyChallanNo || inw.partyBillNo) && (
                    <p className="mt-0.5 text-xs text-muted">
                      {inw.partyChallanNo && `${t('Challan')}: ${inw.partyChallanNo}  `}
                      {inw.partyBillNo && `${t('Bill')}: ${inw.partyBillNo}`}
                    </p>
                  )}
                  <div className="mt-2 flex flex-wrap gap-1.5">
                    {lots.map((l) => (
                      <span key={l.id} className="rounded-pill bg-primary/10 px-2.5 py-1 text-xs font-semibold text-ink">
                        {l.colour} · {l.rolls.length} {t('lumps')} · {numStr(l.metres)} m
                      </span>
                    ))}
                  </div>
                  <div className="mt-2 flex items-center justify-between gap-2">
                    <InwardPhotoAction inwardId={inw.id} hasPhoto={!!inw.photoUrl} />
                    <div className="flex items-center gap-2">
                      <p className="text-sm font-bold text-primary">{numStr(total)} m</p>
                      {admin && (
                        <button
                          type="button"
                          onClick={() => openEdit(inw)}
                          aria-label={t('Edit')}
                          className="rounded-md p-1.5 text-muted transition hover:bg-surface-2 hover:text-ink"
                        >
                          <IconEdit size={16} />
                        </button>
                      )}
                      {canDelete && (
                        <button
                          type="button"
                          onClick={() => del(inw.id)}
                          aria-label={t('Delete')}
                          className="rounded-md p-1.5 text-muted transition hover:bg-danger/10 hover:text-danger"
                        >
                          <IconTrash size={16} />
                        </button>
                      )}
                    </div>
                  </div>
                </div>
              </Card>
            );
          })}
        </div>
      )}

      {canDelete && (
        <DeletedInwards
          liveData={inwH.data}
          onRestored={() => {
            inwH.reload();
            lotsH.reload();
          }}
        />
      )}

      <NewInwardDialog open={open} onClose={() => setOpen(false)} onSaved={() => setOpen(false)} />

      <Dialog
        open={!!editing}
        onClose={editBusy ? () => {} : () => setEditing(null)}
        title={t('Edit stock inward')}
        footer={
          <div className="flex justify-end gap-2">
            <Button variant="outline" onClick={() => setEditing(null)} disabled={editBusy}>
              {t('Cancel')}
            </Button>
            <Button onClick={saveEdit} busy={editBusy}>
              {t('Save')}
            </Button>
          </div>
        }
      >
        <div className="space-y-4">
          <Input label={t('Party')} value={ef.party} onChange={(e) => setEf({ ...ef, party: e.target.value })} />
          <div className="grid gap-4 sm:grid-cols-2">
            <Input label={t('Party challan no.')} value={ef.challan} onChange={(e) => setEf({ ...ef, challan: e.target.value })} />
            <Input label={t('Party bill no.')} value={ef.bill} onChange={(e) => setEf({ ...ef, bill: e.target.value })} />
            <Input label={t('Inward date')} type="date" value={ef.inwDate} onChange={(e) => setEf({ ...ef, inwDate: e.target.value })} />
            <Input label={t('Bill date')} type="date" value={ef.billDate} onChange={(e) => setEf({ ...ef, billDate: e.target.value })} />
          </div>
        </div>
      </Dialog>
    </div>
  );
}
