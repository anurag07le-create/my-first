'use client';

import { forwardRef } from 'react';
import { cn } from '@/lib/cn';
import { Spinner } from '@/components/ui/Spinner';

type Variant = 'primary' | 'gradient' | 'secondary' | 'outline' | 'ghost' | 'soft' | 'danger';
type Size = 'sm' | 'md' | 'lg' | 'icon' | 'icon-sm';

interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: Variant;
  size?: Size;
  busy?: boolean;
  icon?: React.ReactNode;
  iconRight?: React.ReactNode;
  fullWidth?: boolean;
}

const sizes: Record<Size, string> = {
  sm: 'h-9 px-3.5 text-[13px] rounded-sm gap-1.5',
  md: 'h-11 px-[18px] text-sm rounded-md gap-2',
  lg: 'h-[52px] px-6 text-[15px] rounded-md gap-2',
  icon: 'h-11 w-11 rounded-md',
  'icon-sm': 'h-9 w-9 rounded-sm',
};

const variants: Record<Variant, string> = {
  primary:
    'bg-primary text-primary-fg shadow-sm hover:bg-primary-deep hover:shadow-glow',
  gradient:
    'relative bg-primary text-primary-fg shadow-sm hover:shadow-glow before:absolute before:inset-0 before:rounded-[inherit] before:bg-accent-sheen before:opacity-80 hover:before:opacity-100',
  secondary: 'bg-surface text-ink border border-line hover:bg-surface-2 hover:border-line-strong shadow-xs',
  outline: 'border border-line text-ink hover:bg-surface-2 hover:border-line-strong',
  ghost: 'text-ink-2 hover:bg-surface-2 hover:text-ink',
  soft: 'bg-primary-soft text-primary hover:brightness-[0.97]',
  danger: 'bg-danger text-white shadow-sm hover:brightness-110',
};

export const Button = forwardRef<HTMLButtonElement, ButtonProps>(function Button(
  { variant = 'primary', size = 'md', busy, icon, iconRight, fullWidth, className, children, disabled, type, ...rest },
  ref,
) {
  const spinSize = size === 'lg' ? 20 : size === 'sm' ? 15 : 17;
  return (
    <button
      ref={ref}
      type={type ?? 'button'}
      disabled={disabled || busy}
      data-busy={busy ? '' : undefined}
      className={cn(
        'relative inline-flex select-none items-center justify-center overflow-hidden whitespace-nowrap font-head font-bold',
        'transition-[background,box-shadow,transform,color,border-color] duration-150 ease-emphasized',
        'active:scale-[0.98] disabled:pointer-events-none disabled:opacity-50',
        sizes[size],
        variants[variant],
        fullWidth && 'w-full',
        className,
      )}
      {...rest}
    >
      {busy ? (
        <Spinner size={spinSize} className="relative text-current" />
      ) : (
        <>
          {icon && <span className="relative inline-flex shrink-0">{icon}</span>}
          {children != null && <span className="relative">{children}</span>}
          {iconRight && <span className="relative inline-flex shrink-0">{iconRight}</span>}
        </>
      )}
    </button>
  );
});
