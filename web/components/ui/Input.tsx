'use client';

import { forwardRef, useId } from 'react';
import { cn } from '@/lib/cn';

const base =
  'w-full rounded-md bg-surface-2 text-ink placeholder:text-muted/80 border border-line ' +
  'px-3.5 h-11 outline-none transition-[border-color,box-shadow,background] duration-150 ' +
  'focus:border-primary/70 focus:bg-surface focus:ring-4 focus:ring-primary/15';

interface InputProps extends React.InputHTMLAttributes<HTMLInputElement> {
  label?: string;
  error?: string | null;
  icon?: React.ReactNode;
  hint?: string;
  trailing?: React.ReactNode;
}

export const Input = forwardRef<HTMLInputElement, InputProps>(function Input(
  { label, error, icon, hint, trailing, className, id, ...rest },
  ref,
) {
  const auto = useId();
  const inputId = id || rest.name || auto;
  return (
    <div className="w-full">
      {label && (
        <label htmlFor={inputId} className="mb-1.5 block text-[13px] font-semibold text-ink-2">
          {label}
        </label>
      )}
      <div className="relative">
        {icon && (
          <span className="pointer-events-none absolute left-3.5 top-1/2 -translate-y-1/2 text-muted">{icon}</span>
        )}
        <input
          ref={ref}
          id={inputId}
          aria-invalid={error ? true : undefined}
          className={cn(
            base,
            icon && 'pl-10',
            trailing && 'pr-10',
            error && 'border-danger/60 focus:border-danger focus:ring-danger/15',
            className,
          )}
          {...rest}
        />
        {trailing && <span className="absolute right-3 top-1/2 -translate-y-1/2 text-muted">{trailing}</span>}
      </div>
      {error ? (
        <p className="mt-1.5 text-[13px] font-medium text-danger">{error}</p>
      ) : hint ? (
        <p className="mt-1.5 text-xs text-muted">{hint}</p>
      ) : null}
    </div>
  );
});

interface TextareaProps extends React.TextareaHTMLAttributes<HTMLTextAreaElement> {
  label?: string;
  error?: string | null;
}

export const Textarea = forwardRef<HTMLTextAreaElement, TextareaProps>(function Textarea(
  { label, error, className, id, ...rest },
  ref,
) {
  const auto = useId();
  const inputId = id || rest.name || auto;
  return (
    <div className="w-full">
      {label && (
        <label htmlFor={inputId} className="mb-1.5 block text-[13px] font-semibold text-ink-2">
          {label}
        </label>
      )}
      <textarea
        ref={ref}
        id={inputId}
        className={cn(
          'w-full rounded-md bg-surface-2 text-ink placeholder:text-muted/80 border border-line px-3.5 py-3 outline-none transition-[border-color,box-shadow,background] duration-150 focus:border-primary/70 focus:bg-surface focus:ring-4 focus:ring-primary/15 min-h-[92px] resize-y',
          error && 'border-danger/60',
          className,
        )}
        {...rest}
      />
      {error && <p className="mt-1.5 text-[13px] font-medium text-danger">{error}</p>}
    </div>
  );
});
