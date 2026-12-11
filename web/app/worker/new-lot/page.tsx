'use client';

import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { PageHeader } from '@/components/ui/PageHeader';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconChevronLeft, IconCheck } from '@/components/icons';
import { NewLotForm } from '@/components/lots/NewLotForm';

export default function WorkerNewLotPage() {
  const t = useT();
  const router = useRouter();
  const { profile } = useAuth();
  const allowed = !!profile && (profile.roles.includes('cutting') || profile.role === 'cutting' || profile.roles.includes('admin'));
  return (
    <div className="mx-auto max-w-3xl">
      <PageHeader
        title={t('New lot')}
        back={
          <button
            type="button"
            onClick={() => router.push('/worker')}
            className="rounded-md p-1.5 text-muted hover:bg-surface-2 hover:text-ink"
            aria-label={t('Back')}
          >
            <IconChevronLeft size={22} />
          </button>
        }
      />
      {allowed ? (
        <NewLotForm onCreated={() => router.push('/worker')} onCancel={() => router.push('/worker')} />
      ) : (
        <EmptyState icon={<IconCheck size={48} />} title={t('Nothing waiting')} />
      )}
    </div>
  );
}
