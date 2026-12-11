'use client';

import { RoleGuard } from '@/components/providers/RoleGuard';
import { AppShell } from '@/components/shell/AppShell';

export default function WorkerLayout({ children }: { children: React.ReactNode }) {
  return (
    <RoleGuard requireAdmin={false}>
      <AppShell variant="worker">{children}</AppShell>
    </RoleGuard>
  );
}
