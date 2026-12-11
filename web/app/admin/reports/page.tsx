'use client';

import { useMemo, useState } from 'react';
import Link from 'next/link';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { useToast } from '@/components/ui/Toast';
import { IconDownload, IconReports, IconHistory } from '@/components/icons';
import { useT } from '@/lib/i18n/context';
import { REPORTS, REPORT_GROUPS, TIME_BASED, reportRows, toCsv, downloadCsv } from '@/lib/reports';
import { parseYmd, rangeQuery, ymd } from './_range';

function defaultFrom(): string {
  const d = new Date();
  d.setDate(d.getDate() - 30);
  return ymd(d);
}

export default function ReportsPage() {
  const t = useT();
  const toast = useToast();
  const [from, setFrom] = useState<string>(defaultFrom);
  const [to, setTo] = useState<string>(() => ymd(new Date()));
  const [busy, setBusy] = useState<string | null>(null);

  const byKey = useMemo(() => new Map(REPORTS.map((r) => [r.key, r])), []);
  const hasRange = !!(from || to);

  function onFrom(v: string) {
    setFrom(v);
    if (v && to && to < v) setTo(v);
  }
  function onTo(v: string) {
    setTo(v);
    if (v && from && from > v) setFrom(v);
  }

  async function share(key: string) {
    setBusy(key);
    try {
      const timed = TIME_BASED.has(key);
      const rows = await reportRows(key, timed ? parseYmd(from) : undefined, timed ? parseYmd(to) : undefined);
      downloadCsv(`${key}.csv`, toCsv(rows));
      const n = rows.length === 0 ? 0 : rows.length - 1;
      toast.show(`${n} ${n === 1 ? 'row' : 'rows'} in report`);
    } catch (e) {
      toast.show(`${t('Could not build report')}: ${e instanceof Error ? e.message : String(e)}`, { error: true });
    } finally {
      setBusy(null);
    }
  }

  const query = rangeQuery(from, to);

  return (
    <div>
      <PageHeader title={t('Reports')} />

      <Card className="mb-2">
        <div className="mb-3 flex items-center justify-between gap-3">
          <h2 className="font-head text-base font-bold text-ink">{t('Date range')}</h2>
          <Button
            variant="ghost"
            size="sm"
            disabled={!hasRange}
            onClick={() => {
              setFrom('');
              setTo('');
            }}
          >
            {t('Clear')}
          </Button>
        </div>
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:max-w-xl">
          <div>
            <Input type="date" label={t('From')} value={from} max={to || undefined} onChange={(e) => onFrom(e.target.value)} />
            {!from && <p className="mt-1 text-xs text-muted">{t('Any')}</p>}
          </div>
          <div>
            <Input type="date" label={t('To')} value={to} min={from || undefined} onChange={(e) => onTo(e.target.value)} />
            {!to && <p className="mt-1 text-xs text-muted">{t('Any')}</p>}
          </div>
        </div>
        <p className="mt-3 text-sm text-muted">
          {t('Applies to Payment history and Activity log. Other reports always include everything.')}
        </p>
      </Card>

      {REPORT_GROUPS.map((g) => (
        <section key={g.title}>
          <SectionTitle>{t(g.title)}</SectionTitle>
          <div className="grid grid-cols-1 gap-3 md:grid-cols-2 xl:grid-cols-3">
            {g.keys.map((k) => {
              const r = byKey.get(k);
              if (!r) return null;
              const timed = TIME_BASED.has(k);
              const isBusy = busy === k;
              return (
                <Card key={k} className="flex flex-col">
                  <div className="flex items-start gap-3">
                    <span className="mt-0.5 flex h-9 w-9 shrink-0 items-center justify-center rounded-md bg-primary/10 text-primary">
                      <IconReports size={18} />
                    </span>
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-2">
                        <h3 className="font-head text-base font-bold text-ink">{t(r.title)}</h3>
                        {timed && <IconHistory size={16} className="shrink-0 text-primary" />}
                      </div>
                      <p className="mt-1 text-sm text-muted">{t(r.desc)}</p>
                    </div>
                  </div>
                  <div className="mt-auto flex items-center justify-end gap-2 pt-4">
                    <Button
                      variant="outline"
                      size="sm"
                      icon={<IconDownload size={16} />}
                      busy={isBusy}
                      disabled={busy !== null}
                      onClick={() => share(k)}
                    >
                      {t('Share CSV')}
                    </Button>
                    <Link
                      href={`/admin/reports/${k}${timed ? query : ''}`}
                      className="inline-flex h-9 items-center gap-1.5 rounded-md bg-primary px-3.5 text-sm font-semibold text-white transition hover:bg-primary-deep"
                    >
                      {t('View')}
                    </Link>
                  </div>
                </Card>
              );
            })}
          </div>
        </section>
      ))}
    </div>
  );
}
