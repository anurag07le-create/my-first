'use client';

import { cn } from '@/lib/cn';
import { Card } from '@/components/ui/Card';

export interface Column<T> {
  key: string;
  header: React.ReactNode;
  render: (row: T) => React.ReactNode;
  align?: 'left' | 'right' | 'center';
  className?: string;
  /** hide this column on small screens when shown as a table. */
  hideOnMobile?: boolean;
}

/**
 * Responsive data display. On ≥lg it renders a dense table. On phones it renders
 * `mobileCard(row)` as a stacked card list (table → cards), matching the mobile
 * app. If `mobileCard` is omitted, the table scrolls horizontally instead.
 */
export function DataTable<T>({
  columns,
  rows,
  keyFn,
  onRowClick,
  mobileCard,
  empty,
  className,
}: {
  columns: Column<T>[];
  rows: T[];
  keyFn: (row: T, i: number) => string;
  onRowClick?: (row: T) => void;
  mobileCard?: (row: T) => React.ReactNode;
  empty?: React.ReactNode;
  className?: string;
}) {
  if (rows.length === 0 && empty) return <>{empty}</>;

  const align = (a?: string) =>
    a === 'right' ? 'text-right' : a === 'center' ? 'text-center' : 'text-left';

  return (
    <div className={className}>
      {/* Desktop / tablet table */}
      <div className={cn('overflow-x-auto scroll-thin rounded-lg border border-line bg-surface', mobileCard ? 'hidden lg:block' : 'block')}>
        <table className="w-full border-collapse text-sm">
          <thead>
            <tr className="border-b border-line bg-surface-2/50">
              {columns.map((c) => (
                <th
                  key={c.key}
                  className={cn(
                    'px-4 py-3 font-head text-xs font-bold uppercase tracking-wide text-muted',
                    align(c.align),
                    c.hideOnMobile && 'hidden md:table-cell',
                    c.className,
                  )}
                >
                  {c.header}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {rows.map((row, i) => (
              <tr
                key={keyFn(row, i)}
                onClick={onRowClick ? () => onRowClick(row) : undefined}
                className={cn(
                  'border-b border-line/60 last:border-0 transition',
                  onRowClick && 'cursor-pointer hover:bg-surface-2/60',
                )}
              >
                {columns.map((c) => (
                  <td
                    key={c.key}
                    className={cn('px-4 py-3 text-ink', align(c.align), c.hideOnMobile && 'hidden md:table-cell', c.className)}
                  >
                    {c.render(row)}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {/* Mobile cards */}
      {mobileCard && (
        <div className="flex flex-col gap-3 lg:hidden">
          {rows.map((row, i) => (
            <div key={keyFn(row, i)} onClick={onRowClick ? () => onRowClick(row) : undefined}>
              {mobileCard(row)}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
