'use client';

import { StatusPill } from '@/components/ui/Badge';
import { useT } from '@/lib/i18n/context';
import { lotIsClosed, type Lot } from '@/lib/types';

/** Open / Invoiced / Closed pill for a lot. */
export function LotStatus({ lot }: { lot: Lot }) {
  const t = useT();
  if (lotIsClosed(lot)) return <StatusPill fg="#6B7280" bg="#F1F2F6">{t('Closed')}</StatusPill>;
  if (lot.invoiceNo) return <StatusPill fg="#5B4BE4" bg="#ECEAFD">{t('Invoiced')}</StatusPill>;
  return <StatusPill fg="#059669" bg="#D1FAE5">{t('Open')}</StatusPill>;
}
