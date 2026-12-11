'use client';

import { useRouter } from 'next/navigation';
import { useT } from '@/lib/i18n/context';
import { PageHeader } from '@/components/ui/PageHeader';
import { IconChevronLeft } from '@/components/icons';
import { NewLotForm } from '@/components/lots/NewLotForm';

export default function NewLotPage() {
  const t = useT();
  const router = useRouter();
  return (
    <div className="mx-auto max-w-3xl">
      <PageHeader
        title={t('New lot')}
        back={
          <button
            type="button"
            onClick={() => router.push('/admin/lots')}
            className="rounded-md p-1.5 text-muted hover:bg-surface-2 hover:text-ink"
            aria-label={t('Back')}
          >
            <IconChevronLeft size={22} />
          </button>
        }
      />
      <NewLotForm onCreated={(id) => router.push(`/admin/lots/${id}`)} onCancel={() => router.push('/admin/lots')} />
    </div>
  );
}
