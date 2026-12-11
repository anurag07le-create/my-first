'use client';

import { cn } from '@/lib/cn';
import { IconTrendUp, IconTrendDown } from '@/components/icons';

/** Inline area sparkline (SVG). Accent-tinted. */
export function Sparkline({
  data,
  width = 96,
  height = 30,
  className,
  stroke = 'rgb(var(--accent))',
}: {
  data: number[];
  width?: number;
  height?: number;
  className?: string;
  stroke?: string;
}) {
  if (!data || data.length < 2) return <div style={{ width, height }} className={className} />;
  const max = Math.max(...data);
  const min = Math.min(...data);
  const span = max - min || 1;
  const stepX = width / (data.length - 1);
  const pts = data.map((v, i) => [i * stepX, height - 2 - ((v - min) / span) * (height - 4)] as const);
  const line = pts.map((p, i) => `${i ? 'L' : 'M'}${p[0].toFixed(1)},${p[1].toFixed(1)}`).join(' ');
  const area = `${line} L${width},${height} L0,${height} Z`;
  const id = `sp${Math.round(data[0] * 7 + data.length)}`;
  return (
    <svg width={width} height={height} viewBox={`0 0 ${width} ${height}`} className={className} preserveAspectRatio="none">
      <defs>
        <linearGradient id={id} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor={stroke} stopOpacity="0.22" />
          <stop offset="1" stopColor={stroke} stopOpacity="0" />
        </linearGradient>
      </defs>
      <path d={area} fill={`url(#${id})`} />
      <path d={line} fill="none" stroke={stroke} strokeWidth="1.75" strokeLinecap="round" strokeLinejoin="round" />
    </svg>
  );
}

/** ▲/▼ percentage chip. */
export function Trend({ value, className }: { value: number; className?: string }) {
  if (value === 0) return null;
  const up = value > 0;
  return (
    <span
      className={cn(
        'inline-flex items-center gap-0.5 rounded-pill px-1.5 py-0.5 text-[11px] font-bold num',
        up ? 'bg-success-soft text-success-ink' : 'bg-danger-soft text-danger-ink',
        className,
      )}
    >
      {up ? <IconTrendUp size={12} /> : <IconTrendDown size={12} />}
      {Math.abs(value)}%
    </span>
  );
}
