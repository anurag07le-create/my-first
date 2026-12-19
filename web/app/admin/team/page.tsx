'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { Avatar } from '@/components/ui/Avatar';
import { StatusPill } from '@/components/ui/Badge';
import { ConfirmDialog } from '@/components/ui/Dialog';
import { DataTable, type Column } from '@/components/ui/DataTable';
import { EmptyState } from '@/components/ui/EmptyState';
import { PageHeader } from '@/components/ui/PageHeader';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconPlus, IconTeam, IconTrash } from '@/components/icons';
import { useT } from '@/lib/i18n/context';
import { useWorkers } from '@/lib/hooks/data';
import { removeWorker } from '@/lib/db/workers';
import { workTypeLabel, type Worker } from '@/lib/types';
import { WorkerFormDialog } from './_WorkerForm';

export default function TeamPage() {
  const t = useT();
  const router = useRouter();
  const toast = useToast();
  const workers = useWorkers();
  const [formOpen, setFormOpen] = useState(false);
  const [editing, setEditing] = useState<Worker | null>(null);
  const [deleting, setDeleting] = useState<Worker | null>(null);
  const [busy, setBusy] = useState(false);

  const openAdd = () => {
    setEditing(null);
    setFormOpen(true);
  };
  const openEdit = (w: Worker) => {
    setEditing(w);
    setFormOpen(true);
  };

  const confirmDelete = async () => {
    if (!deleting) return;
    setBusy(true);
    try {
      await removeWorker(deleting.id);
      toast.show(`${t('Removed')} ${deleting.fullName}`);
    } catch (e: any) {
      if (e?.code === '23503') toast.show(t('In use on a lot — cannot delete.'), { error: true });
      else toast.show(`${t('Could not delete')}: ${e?.message ?? e}`, { error: true });
    } finally {
      setBusy(false);
      setDeleting(null);
    }
  };

  const types = (w: Worker) => (
    <div className="flex flex-wrap gap-1.5">
      {w.types.map((x) => (
        <StatusPill key={x} className="bg-primary/10 text-primary">
          {t(workTypeLabel[x])}
        </StatusPill>
      ))}
    </div>
  );

  const actions = (w: Worker) => (
    <div className="flex items-center justify-end gap-1" onClick={(e) => e.stopPropagation()}>
      <Button variant="ghost" size="sm" onClick={() => openEdit(w)}>
        {t('Edit')}
      </Button>
      <Button variant="ghost" size="sm" icon={<IconTrash size={16} />} onClick={() => setDeleting(w)}>
        <span className="text-danger">{t('Delete')}</span>
      </Button>
    </div>
  );

  const columns: Column<Worker>[] = [
    {
      key: 'name',
      header: t('Name'),
      render: (w) => (
        <div className="flex items-center gap-3">
          <Avatar path={w.photoUrl} name={w.fullName} size={40} />
          <div className="min-w-0">
            <div className="font-semibold">{w.fullName}</div>
            {w.alterNo && <div className="num text-xs text-muted">#{w.alterNo}</div>}
          </div>
        </div>
      ),
    },
    { key: 'mobile', header: t('Mobile'), render: (w) => <span className="num">{w.mobile}</span> },
    { key: 'types', header: t('Work types'), render: types },
    { key: 'act', header: '', align: 'right', render: actions },
  ];

  const mobileCard = (w: Worker) => (
    <Card interactive className="cursor-pointer">
      <div className="flex items-center gap-3">
        <Avatar path={w.photoUrl} name={w.fullName} size={44} />
        <div className="min-w-0">
          <div className="truncate font-head font-bold text-ink">{w.fullName}</div>
          <div className="text-sm text-muted">
            <span className="num">{w.mobile}</span>
            {w.alterNo && <span className="num"> · #{w.alterNo}</span>}
          </div>
        </div>
      </div>
      {w.types.length > 0 && <div className="mt-3">{types(w)}</div>}
      <div className="mt-2">{actions(w)}</div>
    </Card>
  );

  let body: React.ReactNode;
  if (workers.loading && !workers.data) body = <LoadingView />;
  else if (workers.error && !workers.data)
    body = <ErrorView message={`${t('Could not load people.')}\n${String(workers.error)}`} onRetry={workers.reload} />;
  else {
    body = (
      <DataTable
        columns={columns}
        rows={workers.data ?? []}
        keyFn={(w) => w.id}
        onRowClick={(w) => router.push('/admin/team/' + w.id)}
        mobileCard={mobileCard}
        empty={
          <EmptyState
            icon={<IconTeam size={48} />}
            title={t('No people yet')}
            subtitle={t('Tap "Add person" to add your first worker.')}
            action={
              <Button icon={<IconPlus size={18} />} onClick={openAdd}>
                {t('Add person')}
              </Button>
            }
          />
        }
      />
    );
  }

  return (
    <div>
      <PageHeader
        title={t('Team')}
        actions={
          <Button icon={<IconPlus size={18} />} onClick={openAdd}>
            {t('Add person')}
          </Button>
        }
      />
      {body}
      <WorkerFormDialog open={formOpen} onClose={() => setFormOpen(false)} worker={editing} />
      <ConfirmDialog
        open={!!deleting}
        onClose={() => setDeleting(null)}
        onConfirm={confirmDelete}
        title={t('Delete person?')}
        message={deleting ? `${deleting.fullName} will be removed. This cannot be undone.` : undefined}
        confirmLabel={t('Delete')}
        danger
        busy={busy}
      />
    </div>
  );
}
