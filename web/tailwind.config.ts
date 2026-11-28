import type { Config } from 'tailwindcss';

/**
 * Design tokens ported from the Flutter app (app/lib/core/tokens.dart +
 * theme.dart). Colours are exposed as CSS variables (see globals.css) so
 * light/dark both work; the brand indigo #5B4BE4 is the anchor.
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
        primary: {
          DEFAULT: '#5B4BE4',
          deep: '#3A2FB8',
          fg: '#FFFFFF',
        },
        accent: '#7C3AED',
        mint: '#10B981',
        success: { DEFAULT: '#059669', bg: '#D1FAE5' },
        warning: { DEFAULT: '#B45309', bg: '#FEF3C7' },
        danger: { DEFAULT: '#BE123C', bg: '#FFE4E6' },
        info: { DEFAULT: '#2563EB', bg: '#DBEAFE' },
        // semantic surfaces via CSS variables (theme-aware)
        bg: 'rgb(var(--bg) / <alpha-value>)',
        surface: 'rgb(var(--surface) / <alpha-value>)',
        'surface-2': 'rgb(var(--surface-2) / <alpha-value>)',
        field: 'rgb(var(--field) / <alpha-value>)',
        line: 'rgb(var(--line) / <alpha-value>)',
        ink: 'rgb(var(--ink) / <alpha-value>)',
        muted: 'rgb(var(--muted) / <alpha-value>)',
      },
      fontFamily: {
        sans: ['var(--font-inter)', 'system-ui', 'sans-serif'],
        head: ['var(--font-jakarta)', 'var(--font-inter)', 'system-ui', 'sans-serif'],
      },
      borderRadius: {
        sm: '10px',
        md: '14px',
        lg: '20px',
        xl: '28px',
        pill: '999px',
      },
      boxShadow: {
        soft: '0 10px 20px rgb(0 0 0 / 0.06)',
        'soft-lg': '0 14px 30px rgb(0 0 0 / 0.12)',
        brand: '0 8px 16px rgb(91 75 228 / 0.35)',
      },
      backgroundImage: {
        'brand-gradient': 'linear-gradient(135deg, #6366F1 0%, #7C3AED 100%)',
        'hero-gradient': 'linear-gradient(135deg, #4F46E5 0%, #7C3AED 50%, #A21CAF 100%)',
        'mint-gradient': 'linear-gradient(135deg, #10B981 0%, #059669 100%)',
      },
      keyframes: {
        'fade-in': {
          from: { opacity: '0', transform: 'translateY(4px)' },
          to: { opacity: '1', transform: 'translateY(0)' },
        },
      },
      animation: {
        'fade-in': 'fade-in 0.2s ease-out',
      },
    },
  },
  plugins: [],
};

export default config;
