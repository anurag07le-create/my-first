'use client';

import { useMemo, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Badge } from '@/components/ui/Badge';
import { KpiTile } from '@/components/ui/StatTile';
import { EmptyState } from '@/components/ui/EmptyState';
import { ConfirmDialog } from '@/components/ui/Dialog';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconPlus, IconRupee, IconTrash, IconWallet } from '@/components/icons';
import { useExpenses } from '@/lib/hooks/data';
import { deleteExpense } from '@/lib/db/expenses';
import { useT } from '@/lib/i18n/context';
import { money, dateDMY } from '@/lib/format';
import { expenseKindLabel, type Expense } from '@/lib/shopTypes';
import { AddExpenseDialog } from './AddExpenseDialog';

function inThisMonth(d: Date | null): boolean {
  if (!d) return false;
  const now = new Date();
  return d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth();
}

export default function ExpensesPage() {
  const t = useT();
  const toast = useToast();
  const { data, loading, error, reload } = useExpenses();
  const [open, setOpen] = useState(false);
  const [deleting, setDeleting] = useState<Expense | null>(null);
  const [busy, setBusy] = useState(false);

  const monthTotal = useMemo(() => data.filter((e) => inThisMonth(e.spentOn)).reduce((a, e) => a + e.amount, 0), [data]);
  const salaryTotal = useMemo(
    () => data.filter((e) => e.kind === 'salary' && inThisMonth(e.spentOn)).reduce((a, e) => a + e.amount, 0),
    [data],
  );

  const doDelete = async () => {
    if (!deleting) return;
    setBusy(true);
    try {
      await deleteExpense(deleting.id);
      toast.show(t('Expense deleted'));
      setDeleting(null);
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
      setDeleting(null);
    } finally {
      setBusy(false);
    }
  };

  const metaLine = (e: Expense) => {
    const bits: string[] = [];
    if (e.period) bits.push(e.period);
    if (e.billNo) bits.push(`${t('Bill')}: ${e.billNo}`);
    bits.push(dateDMY(e.spentOn));
    return bits.filter(Boolean).join(' · ');
  };

  return (
    <div className="mx-auto max-w-4xl pb-10">
      <PageHeader
        title={t('Expenses & salaries')}
        subtitle={t('Vendor bills, rent, electricity and manager salaries.')}
        actions={
          <Button icon={<IconPlus size={18} />} onClick={() => setOpen(true)}>
            {t('Add expense')}
          </Button>
        }
      />

      <div className="mb-6 grid gap-4 sm:grid-cols-2">
        <KpiTile label={t('This month')} value={money(monthTotal)} icon={<IconRupee size={18} />} tone="accent" />
        <KpiTile label={t('Salaries this month')} value={money(salaryTotal)} icon={<IconWallet size={18} />} tone="info" />
      </div>

      {loading && data.length === 0 ? (
        <LoadingView />
      ) : error ? (
        <ErrorView message={error} onRetry={reload} />
      ) : data.length === 0 ? (
        <Card>
          <EmptyState
            icon={<IconRupee size={48} />}
            title={t('No expenses yet')}
            subtitle={t('Record a vendor bill, rent, electricity or a salary.')}
            action={
              <Button icon={<IconPlus size={18} />} onClick={() => setOpen(true)}>
                {t('Add expense')}
              </Button>
            }
          />
        </Card>
      ) : (
        <Card padding="p-0">
          <ul className="divide-y divide-line">
            {data.map((e) => (
              <li key={e.id} className="flex items-center gap-3 p-3.5">
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="font-bold text-ink">{e.payee || t(expenseKindLabel[e.kind])}</span>
                    <Badge tone="neutral">{t(expenseKindLabel[e.kind])}</Badge>
                  </div>
                  <p className="mt-0.5 text-xs text-muted">{metaLine(e)}</p>
                  {e.note && <p className="mt-0.5 truncate text-xs text-muted">{e.note}</p>}
                </div>
                <span className="num shrink-0 font-bold text-ink">{money(e.amount)}</span>
                <button
                  onClick={() => setDeleting(e)}
                  aria-label={t('Delete')}
                  className="shrink-0 rounded-md p-1.5 text-muted transition hover:bg-danger/10 hover:text-danger"
                >
                  <IconTrash size={16} />
                </button>
              </li>
            ))}
          </ul>
        </Card>
      )}

      <AddExpenseDialog open={open} onClose={() => setOpen(false)} onSaved={() => setOpen(false)} />

      <ConfirmDialog
        open={!!deleting}
        onClose={() => setDeleting(null)}
        onConfirm={doDelete}
        title={t('Delete this expense?')}
        message={deleting ? `${t(expenseKindLabel[deleting.kind])} · ${money(deleting.amount)}` : undefined}
        confirmLabel={t('Delete')}
        danger
        busy={busy}
      />
    </div>
  );
}
