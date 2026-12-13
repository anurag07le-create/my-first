'use client';

import { useEffect, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input, Textarea } from '@/components/ui/Input';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { useShopSettings } from '@/lib/hooks/data';
import { upsertShopSettings } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { useAuth } from '@/components/providers/AuthProvider';
import { canEditShopSettings } from '@/lib/types';

export default function ShopSettingsPage() {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const { data, loading, error, reload } = useShopSettings();
  const canEdit = canEditShopSettings(profile);

  const [firm, setFirm] = useState('');
  const [address, setAddress] = useState('');
  const [firmGst, setFirmGst] = useState('');
  const [firmMobile, setFirmMobile] = useState('');
  const [terms, setTerms] = useState('');
  const [challanNext, setChallanNext] = useState('1');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (data) {
      setFirm(data.firm);
      setAddress(data.address);
      setFirmGst(data.firmGst);
      setFirmMobile(data.firmMobile);
      setTerms(data.terms);
      setChallanNext(String(data.challanNext));
    }
  }, [data]);

  const save = async () => {
    if (!firm.trim()) return toast.show(t('Enter the firm name'), { error: true });
    setBusy(true);
    try {
      await upsertShopSettings({
        firm,
        address,
        firmGst,
        firmMobile,
        terms,
        challanNext: parseInt(challanNext, 10) || 1,
      });
      toast.show(t('Saved'));
      reload();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="mx-auto max-w-2xl pb-10">
      <PageHeader title={t('Shop settings')} subtitle={t('The letterhead and rules printed on every challan.')} />

      {!canEdit ? (
        <Card>
          <p className="text-sm text-muted">{t('Only a Shop admin can change the challan series and firm letterhead.')}</p>
        </Card>
      ) : loading ? (
        <LoadingView />
      ) : error ? (
        <ErrorView message={error} onRetry={reload} />
      ) : (
        <Card>
          <form
            className="space-y-4"
            onSubmit={(e) => {
              e.preventDefault();
              save();
            }}
          >
            <Input label={t('Firm name')} value={firm} onChange={(e) => setFirm(e.target.value)} />
            <Textarea label={t('Address')} value={address} onChange={(e) => setAddress(e.target.value)} className="min-h-[70px]" />
            <div className="grid gap-4 sm:grid-cols-2">
              <Input label={t('Firm GST no.')} value={firmGst} onChange={(e) => setFirmGst(e.target.value)} />
              <Input label={t('Firm mobile')} inputMode="tel" value={firmMobile} onChange={(e) => setFirmMobile(e.target.value)} />
            </div>
            <div className="grid gap-4 sm:grid-cols-2">
              <Input
                label={t('Next challan number')}
                inputMode="numeric"
                value={challanNext}
                onChange={(e) => setChallanNext(e.target.value.replace(/\D/g, ''))}
              />
            </div>
            <Textarea
              label={t('Challan rules (one per line)')}
              value={terms}
              onChange={(e) => setTerms(e.target.value)}
              className="min-h-[180px] font-mono text-[13px]"
            />
            <div className="flex justify-end">
              <Button type="submit" busy={busy}>
                {t('Save')}
              </Button>
            </div>
          </form>
        </Card>
      )}
    </div>
  );
}
