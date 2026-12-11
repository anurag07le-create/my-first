'use client';

import { useRef } from 'react';
import { cn } from '@/lib/cn';

/** OTP-style PIN entry: `length` single-digit boxes, auto-advance, paste, mask. */
export function PinInput({
  value,
  onChange,
  length = 6,
  error,
  autoFocus,
  onComplete,
}: {
  value: string;
  onChange: (v: string) => void;
  length?: number;
  error?: boolean;
  autoFocus?: boolean;
  onComplete?: (v: string) => void;
}) {
  const refs = useRef<(HTMLInputElement | null)[]>([]);
  const chars = value.split('').slice(0, length);

  const setAt = (i: number, ch: string) => {
    const digit = ch.replace(/\D/g, '').slice(-1);
    const arr = value.split('');
    arr[i] = digit;
    const next = arr.join('').slice(0, length);
    onChange(next);
    if (digit && i < length - 1) refs.current[i + 1]?.focus();
    if (next.length === length && !next.includes('') && onComplete) onComplete(next);
  };

  const onKey = (i: number, e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === 'Backspace') {
      if (!chars[i] && i > 0) {
        refs.current[i - 1]?.focus();
        const arr = value.split('');
        arr[i - 1] = '';
        onChange(arr.join(''));
        e.preventDefault();
      }
    } else if (e.key === 'ArrowLeft' && i > 0) refs.current[i - 1]?.focus();
    else if (e.key === 'ArrowRight' && i < length - 1) refs.current[i + 1]?.focus();
  };

  const onPaste = (e: React.ClipboardEvent) => {
    const digits = e.clipboardData.getData('text').replace(/\D/g, '').slice(0, length);
    if (digits) {
      onChange(digits);
      e.preventDefault();
      refs.current[Math.min(digits.length, length - 1)]?.focus();
      if (digits.length === length && onComplete) onComplete(digits);
    }
  };

  return (
    <div className="flex gap-2" onPaste={onPaste} role="group" aria-label={`${length}-digit PIN`}>
      {Array.from({ length }).map((_, i) => (
        <input
          key={i}
          ref={(el) => {
            refs.current[i] = el;
          }}
          type="password"
          inputMode="numeric"
          aria-label={`PIN digit ${i + 1} of ${length}`}
          autoComplete={i === 0 ? 'one-time-code' : 'off'}
          autoFocus={autoFocus && i === 0}
          maxLength={1}
          value={chars[i] ?? ''}
          onChange={(e) => setAt(i, e.target.value)}
          onKeyDown={(e) => onKey(i, e)}
          onFocus={(e) => e.target.select()}
          className={cn(
            'h-14 min-w-0 flex-1 rounded-md border bg-surface-2 text-center text-xl font-bold num text-ink outline-none transition-[border-color,box-shadow,background] duration-150',
            'focus:border-primary focus:bg-surface focus:ring-4 focus:ring-primary/15',
            error ? 'border-danger/60' : 'border-line',
          )}
        />
      ))}
    </div>
  );
}
