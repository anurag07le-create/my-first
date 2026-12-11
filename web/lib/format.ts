/** Formatting helpers ported from app/lib/core/format.dart. */

const _money0 = new Intl.NumberFormat('en-IN', {
  style: 'currency',
  currency: 'INR',
  maximumFractionDigits: 0,
});
const _money2 = new Intl.NumberFormat('en-IN', {
  style: 'currency',
  currency: 'INR',
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

/** ₹1,23,456 (no paise unless fractional). */
export function money(n: number): string {
  const rounded = Math.round(n * 100) / 100;
  return rounded === Math.round(rounded) ? _money0.format(rounded) : _money2.format(rounded);
}

const _short = new Intl.DateTimeFormat('en-IN', {
  day: 'numeric',
  month: 'short',
  hour: 'numeric',
  minute: '2-digit',
  hour12: true,
});
const _dateOnly = new Intl.DateTimeFormat('en-IN', {
  day: 'numeric',
  month: 'short',
  year: 'numeric',
});

export function dateShort(t?: Date | null): string {
  return t ? _short.format(t) : '';
}
export function dateOnly(t?: Date | null): string {
  return t ? _dateOnly.format(t) : '';
}

/** Lot number display: pad to 3 digits (001). */
export function lotLabel(n: number): string {
  return String(n).padStart(3, '0');
}

/** Plain number: integer when whole, else 2dp (reports). */
export function numStr(v: number): string {
  return v === Math.round(v) ? String(Math.round(v)) : v.toFixed(2);
}

const pad2 = (n: number) => String(n).padStart(2, '0');

/** Local date as yyyy-mm-dd (for <input type="date"> defaults). */
export function todayStr(d: Date = new Date()): string {
  return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}`;
}

/** dd/MM/yyyy (printed challan dates). Accepts a Date or a yyyy-mm-dd string. */
export function dateDMY(t?: Date | string | null): string {
  if (!t) return '';
  const d = typeof t === 'string' ? new Date(t) : t;
  if (isNaN(d.getTime())) return '';
  return `${pad2(d.getDate())}/${pad2(d.getMonth() + 1)}/${d.getFullYear()}`;
}
