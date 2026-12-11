'use client';

import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { money } from '@/lib/format';

export const COLORS = { primary: '#5B4BE4', mint: '#10B981', info: '#2563EB', warning: '#B45309' };
const AXIS = { fontSize: 11, fill: '#6B7280' };
const GRID = '#E5E7EB';

export function short(v: number): string {
  if (v >= 100000) return `${(v / 100000).toFixed(1)}L`;
  if (v >= 1000) return `${(v / 1000).toFixed(v >= 10000 ? 0 : 1)}k`;
  return v.toFixed(0);
}

export interface DayPoint {
  label: string; // d/m
  value: number;
}

function tipStyle() {
  return {
    contentStyle: { borderRadius: 10, border: '1px solid #E5E7EB', fontSize: 12, boxShadow: '0 4px 12px rgba(0,0,0,.08)' },
    cursor: { fill: 'rgba(91,75,228,0.06)' },
  };
}

/** Pieces packed per day (bars). */
export function OutputChart({ data, unit }: { data: DayPoint[]; unit: string }) {
  return (
    <div className="h-52 w-full lg:h-64">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} margin={{ top: 8, right: 4, left: -8, bottom: 0 }}>
          <CartesianGrid vertical={false} stroke={GRID} />
          <XAxis dataKey="label" tick={AXIS} tickLine={false} axisLine={false} interval="preserveStartEnd" minTickGap={14} />
          <YAxis tick={AXIS} tickLine={false} axisLine={false} tickFormatter={short} width={40} allowDecimals={false} />
          <Tooltip {...tipStyle()} formatter={(v: number) => [`${v} ${unit}`, '']} separator="" />
          <Bar dataKey="value" fill={COLORS.primary} radius={[4, 4, 0, 0]} maxBarSize={22} />
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}

/** Payments per day (smooth area). */
export function PaymentsChart({ data }: { data: DayPoint[] }) {
  return (
    <div className="h-52 w-full lg:h-64">
      <ResponsiveContainer width="100%" height="100%">
        <AreaChart data={data} margin={{ top: 8, right: 8, left: -8, bottom: 0 }}>
          <defs>
            <linearGradient id="payfill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor={COLORS.mint} stopOpacity={0.3} />
              <stop offset="100%" stopColor={COLORS.mint} stopOpacity={0.02} />
            </linearGradient>
          </defs>
          <CartesianGrid vertical={false} stroke={GRID} />
          <XAxis dataKey="label" tick={AXIS} tickLine={false} axisLine={false} interval="preserveStartEnd" minTickGap={14} />
          <YAxis tick={AXIS} tickLine={false} axisLine={false} tickFormatter={short} width={44} />
          <Tooltip {...tipStyle()} formatter={(v: number) => [money(v), '']} separator="" />
          <Area type="monotone" dataKey="value" stroke={COLORS.mint} strokeWidth={3} fill="url(#payfill)" dot={false} />
        </AreaChart>
      </ResponsiveContainer>
    </div>
  );
}

export interface WaitPoint {
  label: string;
  value: number;
  color: string;
}

/** Work waiting by stage (bars coloured per stage). */
export function WaitingChart({ data, unit }: { data: WaitPoint[]; unit: string }) {
  return (
    <div className="h-52 w-full lg:h-64">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} margin={{ top: 8, right: 4, left: -8, bottom: 0 }}>
          <CartesianGrid vertical={false} stroke={GRID} />
          <XAxis dataKey="label" tick={{ ...AXIS, fontSize: 12 }} tickLine={false} axisLine={false} />
          <YAxis tick={AXIS} tickLine={false} axisLine={false} tickFormatter={short} width={40} allowDecimals={false} />
          <Tooltip {...tipStyle()} formatter={(v: number) => [`${v} ${unit}`, '']} separator="" />
          <Bar dataKey="value" radius={[6, 6, 0, 0]} maxBarSize={56}>
            {data.map((d) => (
              <Cell key={d.label} fill={d.color} />
            ))}
          </Bar>
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}

/** Open vs closed lots donut. */
export function LotsDonut({ open, closed, openLabel, closedLabel }: { open: number; closed: number; openLabel: string; closedLabel: string }) {
  const data = [
    ...(open > 0 ? [{ name: openLabel, value: open, color: COLORS.primary }] : []),
    ...(closed > 0 ? [{ name: closedLabel, value: closed, color: COLORS.mint }] : []),
  ];
  return (
    <div className="flex items-center gap-4">
      <div className="h-44 flex-1">
        <ResponsiveContainer width="100%" height="100%">
          <PieChart>
            <Pie data={data} dataKey="value" innerRadius={44} outerRadius={72} paddingAngle={2} stroke="none">
              {data.map((d) => (
                <Cell key={d.name} fill={d.color} />
              ))}
            </Pie>
            <Tooltip {...tipStyle()} />
          </PieChart>
        </ResponsiveContainer>
      </div>
      <div className="flex flex-col gap-2 pr-2 text-sm text-ink">
        <Legend color={COLORS.primary} text={`${openLabel} (${open})`} />
        <Legend color={COLORS.mint} text={`${closedLabel} (${closed})`} />
      </div>
    </div>
  );
}

function Legend({ color, text }: { color: string; text: string }) {
  return (
    <span className="flex items-center gap-2">
      <span className="h-3 w-3 rounded-[3px]" style={{ background: color }} />
      {text}
    </span>
  );
}
