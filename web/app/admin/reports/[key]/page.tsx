'use client';

import { Suspense, useCallback, useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { useParams, useSearchParams } from 'next/navigation';
import { PageHeader } from '@/components/ui/PageHeader';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconChevronLeft, IconDownload } from '@/components/icons';
import { useT } from '@/lib/i18n/context';
import { REPORTS, TIME_BASED, reportRows, toCsv, downloadCsv } from '@/lib/reports';
import { parseYmd } from '../_range';

function ReportView() {
  const t = useT();
  const toast = useToast();
  const params = useParams<{ key: string }>();
  const search = useSearchParams();
  const key = decodeURIComponent(String(params?.key ?? ''));
  const fromStr = search.get('from');
  const toStr = search.get('to');

  const info = REPORTS.find((r) => r.key === key);
  const title = info ? t(info.title) : t('Reports');

  const [rows, setRows] = useState<string[][] | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setRows(null);
    setError(null);
    try {
      const timed = TIME_BASED.has(key);
      setRows(await reportRows(key, timed ? parseYmd(fromStr) : undefined, timed ? parseYmd(toStr) : undefined));
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  }, [key, fromStr, toStr]);

  useEffect(() => {
    load();
  }, [load]);

  function share() {
    try {
      downloadCsv(`${key}.csv`, toCsv(rows ?? []));
    } catch (e) {
      toast.show(`${t('Could not share report')}: ${e instanceof Error ? e.message : String(e)}`, { error: true });
    }
  }

  const header = rows?.[0] ?? [];
  const data = useMemo(() => (rows ? rows.slice(1) : []), [rows]);
  const n = data.length;
  const cell = (r: string[], i: number) => (i < r.length ? r[i] : '');

  const back = (
    <Link
      href="/admin/reports"
      aria-label={t('Reports')}
      className="-ml-2 flex h-10 w-10 items-center justify-center rounded-full text-ink transition hover:bg-surface-2"
    >
      <IconChevronLeft size={22} />
    </Link>
  );

  return (
    <div>
      <PageHeader
        title={title}
        subtitle={info ? t(info.desc) : undefined}
        back={back}
        actions={
          <Button variant="primary" size="sm" icon={<IconDownload size={16} />} onClick={share} disabled={!rows}>
            {t('Share CSV')}
          </Button>
        }
      />

      {error ? (
        <ErrorView message={`${t('Could not load report')}: ${error}`} onRetry={load} />
      ) : rows === null ? (
        <LoadingView />
      ) : n === 0 ? (
        <EmptyState title={t('No data')} subtitle={t('This report has no rows for the selected range.')} />
      ) : (
        <>
          <p className="mb-2 text-xs font-semibold text-muted">{`${n} ${n === 1 ? 'row' : 'rows'}`}</p>
          <div className="max-h-[calc(100vh-14rem)] overflow-auto scroll-thin rounded-lg border border-line bg-surface shadow-soft">
            <table className="w-max min-w-full border-collapse text-sm">
              <thead className="sticky top-0 z-10">
                <tr className="bg-[#EFEDFC] dark:bg-surface-2">
                  {header.map((h, i) => (
                    <th
                      key={i}
                      className="whitespace-nowrap border-b border-line px-4 py-3 text-left font-head text-xs font-extrabold uppercase tracking-wide text-primary"
                    >
                      {h}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {data.map((r, ri) => (
                  <tr key={ri} className={ri % 2 ? 'bg-surface-2/50' : ''}>
                    {header.map((_, ci) => (
                      <td key={ci} className="whitespace-nowrap border-b border-line/50 px-4 py-2.5 text-ink">
                        {cell(r, ci)}
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </>
      )}
    </div>
  );
}

export default function ReportViewPage() {
  return (
    <Suspense fallback={<LoadingView />}>
      <ReportView />
    </Suspense>
  );
}
