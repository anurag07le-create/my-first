'use client';

import { ShopGuard } from '@/components/providers/ShopGuard';
import { ShopShell } from '@/components/shell/ShopShell';

export default function ShopLayout({ children }: { children: React.ReactNode }) {
  return (
    <ShopGuard>
      <ShopShell>{children}</ShopShell>
    </ShopGuard>
  );
}
