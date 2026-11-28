'use client';

import { forwardRef } from 'react';
import { cn } from '@/lib/cn';

const fieldBase =
  'w-full rounded-md bg-field text-ink placeholder:text-muted border border-transparent ' +
  'px-4 py-3 outline-none transition focus:border-primary focus:ring-2 focus:ring-primary/30';

interface InputProps extends React.InputHTMLAttributes<HTMLInputElement> {
  label?: string;
  error?: string | null;
  icon?: React.ReactNode;
  hint?: string;
}

export const Input = forwardRef<HTMLInputElement, InputProps>(function Input(
  { label, error, icon, hint, className, id, ...rest },
  ref,
) {
  const inputId = id || rest.name;
  return (
    <div className="w-full">
      {label && (
        <label htmlFor={inputId} className="mb-1.5 block text-sm font-semibold text-ink">
          {label}
        </label>
      )}
      <div className="relative">
        {icon && (
          <span className="pointer-events-none absolute left-3.5 top-1/2 -translate-y-1/2 text-muted">
            {icon}
          </span>
        )}
        <input
          ref={ref}
          id={inputId}
          className={cn(fieldBase, icon && 'pl-11', error && 'border-danger focus:border-danger focus:ring-danger/30', className)}
          {...rest}
        />
      </div>
      {error ? (
        <p className="mt-1 text-sm font-medium text-danger">{error}</p>
      ) : hint ? (
        <p className="mt-1 text-xs text-muted">{hint}</p>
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
  const inputId = id || rest.name;
  return (
    <div className="w-full">
      {label && (
        <label htmlFor={inputId} className="mb-1.5 block text-sm font-semibold text-ink">
          {label}
        </label>
      )}
      <textarea
        ref={ref}
        id={inputId}
        className={cn(fieldBase, 'min-h-[88px] resize-y', error && 'border-danger', className)}
        {...rest}
      />
      {error && <p className="mt-1 text-sm font-medium text-danger">{error}</p>}
    </div>
  );
});
