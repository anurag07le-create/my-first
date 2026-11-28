'use client';

import { cn } from '@/lib/cn';
import { Card } from '@/components/ui/Card';

/** A compact label/number tile (used in dashboards), ported from StatTile. */
export function StatTile({
  label,
  value,
  color = '#5B4BE4',
  icon,
  className,
}: {
  label: string;
  value: string;
  color?: string;
  icon?: React.ReactNode;
  className?: string;
}) {
  return (
    <Card className={cn('flex flex-col gap-1', className)}>
      {icon && (
        <span className="mb-1" style={{ color }}>
          {icon}
        </span>
      )}
      <div className="font-head text-2xl font-extrabold tabular leading-none" style={{ color }}>
        {value}
      </div>
      <div className="text-sm text-muted">{label}</div>
    </Card>
  );
}
