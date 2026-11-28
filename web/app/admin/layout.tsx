'use client';

import { RoleGuard } from '@/components/providers/RoleGuard';
import { AppShell } from '@/components/shell/AppShell';

export default function AdminLayout({ children }: { children: React.ReactNode }) {
  return (
    <RoleGuard requireAdmin>
      <AppShell variant="admin">{children}</AppShell>
    </RoleGuard>
  );
}
