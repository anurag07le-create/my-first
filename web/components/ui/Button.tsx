'use client';

import { forwardRef } from 'react';
import { cn } from '@/lib/cn';
import { Spinner } from '@/components/ui/Spinner';

type Variant = 'primary' | 'gradient' | 'outline' | 'ghost' | 'danger';
type Size = 'sm' | 'md' | 'lg';

interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: Variant;
  size?: Size;
  busy?: boolean;
  icon?: React.ReactNode;
  fullWidth?: boolean;
}

const sizes: Record<Size, string> = {
  sm: 'h-9 px-3.5 text-sm rounded-md gap-1.5',
  md: 'h-11 px-5 text-[15px] rounded-md gap-2',
  lg: 'h-[54px] px-6 text-base rounded-md gap-2',
};

const variants: Record<Variant, string> = {
  primary: 'bg-primary text-white hover:bg-primary-deep shadow-brand/40 active:scale-[0.99]',
  gradient:
    'bg-brand-gradient text-white shadow-brand hover:brightness-105 active:scale-[0.99]',
  outline: 'border border-line bg-surface text-ink hover:bg-surface-2',
  ghost: 'text-primary hover:bg-primary/10',
  danger: 'bg-danger text-white hover:brightness-110 active:scale-[0.99]',
};

export const Button = forwardRef<HTMLButtonElement, ButtonProps>(function Button(
  { variant = 'primary', size = 'md', busy, icon, fullWidth, className, children, disabled, ...rest },
  ref,
) {
  return (
    <button
      ref={ref}
      disabled={disabled || busy}
      className={cn(
        'inline-flex items-center justify-center font-head font-bold transition-all',
        'disabled:opacity-55 disabled:pointer-events-none select-none',
        sizes[size],
        variants[variant],
        fullWidth && 'w-full',
        className,
      )}
      {...rest}
    >
      {busy ? (
        <Spinner size={size === 'lg' ? 22 : 18} className="text-current" />
      ) : (
        <>
          {icon}
          {children}
        </>
      )}
    </button>
  );
});
