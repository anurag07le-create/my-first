import type { Config } from 'tailwindcss';
import animate from 'tailwindcss-animate';

/**
 * "Refined operator console" design system. Neutral-first canvas with a single
 * indigo accent (#5B4BE4). All colours are CSS variables (globals.css) so
 * light/dark both work and components never hard-code hex.
 */
const config: Config = {
  darkMode: 'class',
  content: [
    './app/**/*.{ts,tsx}',
    './components/**/*.{ts,tsx}',
    './lib/**/*.{ts,tsx}',
  ],
  theme: {
    extend: {
      colors: {
        // theme-aware neutrals
        bg: 'rgb(var(--bg) / <alpha-value>)',
        surface: 'rgb(var(--surface) / <alpha-value>)',
        'surface-2': 'rgb(var(--surface-2) / <alpha-value>)',
        'surface-3': 'rgb(var(--surface-3) / <alpha-value>)',
        field: 'rgb(var(--surface-2) / <alpha-value>)',
        line: 'rgb(var(--line) / <alpha-value>)',
        'line-strong': 'rgb(var(--line-strong) / <alpha-value>)',
        ink: 'rgb(var(--ink) / <alpha-value>)',
        'ink-2': 'rgb(var(--ink-2) / <alpha-value>)',
        muted: 'rgb(var(--muted) / <alpha-value>)',
        // accent (brand indigo) — aliased to `primary` for back-compat
        accent: {
          DEFAULT: 'rgb(var(--accent) / <alpha-value>)',
          soft: 'rgb(var(--accent-soft) / <alpha-value>)',
          ink: 'rgb(var(--accent-ink) / <alpha-value>)',
        },
        primary: {
          DEFAULT: 'rgb(var(--accent) / <alpha-value>)',
          deep: 'rgb(var(--accent-deep) / <alpha-value>)',
          soft: 'rgb(var(--accent-soft) / <alpha-value>)',
          fg: 'rgb(var(--accent-ink) / <alpha-value>)',
        },
        // semantics
        success: { DEFAULT: 'rgb(var(--success) / <alpha-value>)', soft: 'rgb(var(--success-soft) / <alpha-value>)', bg: 'rgb(var(--success-soft) / <alpha-value>)', ink: 'rgb(var(--success-ink) / <alpha-value>)' },
        warning: { DEFAULT: 'rgb(var(--warning) / <alpha-value>)', soft: 'rgb(var(--warning-soft) / <alpha-value>)', bg: 'rgb(var(--warning-soft) / <alpha-value>)', ink: 'rgb(var(--warning-ink) / <alpha-value>)' },
        danger: { DEFAULT: 'rgb(var(--danger) / <alpha-value>)', soft: 'rgb(var(--danger-soft) / <alpha-value>)', bg: 'rgb(var(--danger-soft) / <alpha-value>)', ink: 'rgb(var(--danger-ink) / <alpha-value>)' },
        info: { DEFAULT: 'rgb(var(--info) / <alpha-value>)', soft: 'rgb(var(--info-soft) / <alpha-value>)', bg: 'rgb(var(--info-soft) / <alpha-value>)', ink: 'rgb(var(--info-ink) / <alpha-value>)' },
        ring: 'rgb(var(--ring) / <alpha-value>)',
      },
      fontFamily: {
        sans: ['var(--font-inter)', 'system-ui', 'sans-serif'],
        head: ['var(--font-jakarta)', 'var(--font-inter)', 'system-ui', 'sans-serif'],
        mono: ['var(--font-mono)', 'ui-monospace', 'SFMono-Regular', 'monospace'],
      },
      fontSize: {
        overline: ['0.6875rem', { lineHeight: '1', letterSpacing: '0.09em' }],
      },
      borderRadius: {
        xs: '8px',
        sm: '10px',
        md: '12px',
        lg: '16px',
        xl: '20px',
        '2xl': '28px',
        pill: '999px',
      },
      boxShadow: {
        xs: '0 1px 2px rgb(16 18 28 / 0.04)',
        sm: '0 2px 6px rgb(16 18 28 / 0.06), 0 1px 2px rgb(16 18 28 / 0.04)',
        md: '0 10px 28px -8px rgb(16 18 28 / 0.12), 0 2px 6px -2px rgb(16 18 28 / 0.06)',
        lg: '0 24px 56px -16px rgb(16 18 28 / 0.22), 0 8px 20px -10px rgb(16 18 28 / 0.12)',
        glow: '0 8px 24px -6px rgb(var(--accent) / 0.40)',
        'inner-top': 'inset 0 1px 0 0 rgb(255 255 255 / 0.08)',
      },
      backgroundImage: {
        'accent-sheen': 'linear-gradient(180deg, rgb(255 255 255 / 0.14), rgb(255 255 255 / 0) 60%)',
        'grid-dots': 'radial-gradient(rgb(var(--line-strong) / 0.5) 1px, transparent 1px)',
        'brand-gradient': 'linear-gradient(150deg, #7c6cff, #5b4be4 55%, #3a2fb8)',
      },
      backgroundSize: {
        'dots-sm': '22px 22px',
      },
      keyframes: {
        'fade-up': { from: { opacity: '0', transform: 'translateY(6px)' }, to: { opacity: '1', transform: 'translateY(0)' } },
        'scale-in': { from: { opacity: '0', transform: 'scale(0.97)' }, to: { opacity: '1', transform: 'scale(1)' } },
        'slide-up': { from: { transform: 'translateY(100%)' }, to: { transform: 'translateY(0)' } },
        shimmer: { '100%': { transform: 'translateX(100%)' } },
        'spin-slow': { to: { transform: 'rotate(360deg)' } },
      },
      animation: {
        'fade-up': 'fade-up 0.26s cubic-bezier(0.22,1,0.36,1)',
        'scale-in': 'scale-in 0.2s cubic-bezier(0.22,1,0.36,1)',
        'slide-up': 'slide-up 0.28s cubic-bezier(0.22,1,0.36,1)',
        shimmer: 'shimmer 1.6s infinite',
      },
      transitionTimingFunction: {
        emphasized: 'cubic-bezier(0.22,1,0.36,1)',
      },
    },
  },
  plugins: [animate],
};

export default config;
