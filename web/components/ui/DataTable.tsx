'use client';

import { cn } from '@/lib/cn';

export interface Column<T> {
  key: string;
  header: React.ReactNode;
  render: (row: T) => React.ReactNode;
  align?: 'left' | 'right' | 'center';
  className?: string;
  hideOnMobile?: boolean;
}

/**
 * Responsive data display: a dense table ≥lg, stacked `mobileCard`s below.
 * Numeric columns should pass `align:'right'` and a `num` className for mono.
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

  const align = (a?: string) => (a === 'right' ? 'text-right' : a === 'center' ? 'text-center' : 'text-left');

  return (
    <div className={className}>
      <div
        className={cn(
          'overflow-x-auto scroll-thin rounded-lg border border-line bg-surface shadow-sm',
          mobileCard ? 'hidden lg:block' : 'block',
        )}
      >
        <table className="w-full border-collapse text-sm">
          <thead>
            <tr className="border-b border-line">
              {columns.map((c) => (
                <th
                  key={c.key}
                  className={cn(
                    'bg-surface-2 px-4 py-2.5 overline',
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
                onKeyDown={
                  onRowClick
                    ? (e) => {
                        if (e.key === 'Enter' || e.key === ' ') {
                          e.preventDefault();
                          onRowClick(row);
                        }
                      }
                    : undefined
                }
                tabIndex={onRowClick ? 0 : undefined}
                role={onRowClick ? 'button' : undefined}
                className={cn(
                  'border-b border-line/60 last:border-0 transition-colors',
                  onRowClick && 'cursor-pointer hover:bg-surface-2/70 focus-visible:bg-surface-2',
                )}
              >
                {columns.map((c) => (
                  <td
                    key={c.key}
                    className={cn(
                      'px-4 py-3 text-ink',
                      align(c.align),
                      c.hideOnMobile && 'hidden md:table-cell',
                      c.className,
                    )}
                  >
                    {c.render(row)}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {mobileCard && (
        <div className="flex flex-col gap-3 lg:hidden">
          {rows.map((row, i) => (
            <div
              key={keyFn(row, i)}
              onClick={onRowClick ? () => onRowClick(row) : undefined}
              onKeyDown={
                onRowClick
                  ? (e) => {
                      if (e.key === 'Enter') onRowClick(row);
                    }
                  : undefined
              }
              tabIndex={onRowClick ? 0 : undefined}
              role={onRowClick ? 'button' : undefined}
            >
              {mobileCard(row)}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
