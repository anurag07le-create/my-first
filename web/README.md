# My First — Web app

A Next.js 14 (App Router, TypeScript, Tailwind) web app with full feature parity
to the "My First" Flutter mobile app (`../app`), running on the **same Supabase
backend**. Installable PWA, fully responsive (phone + laptop), English / Hindi /
Gujarati.

## Run locally

```bash
cd web
npm install
npm run dev        # http://localhost:3000
```

The Supabase URL and publishable (anon) key have safe public defaults baked in
(see `lib/env.ts`), so it runs out of the box. To override, copy `.env.example`
to `.env.local`.

Scripts: `npm run dev`, `npm run build`, `npm run start`, `npm run typecheck`.

## Deploy to Vercel

The app lives in the `web/` subdirectory of this repo, so:

1. Import the GitHub repo in Vercel.
2. **Set "Root Directory" to `web`** (Project Settings → General → Root Directory).
   Framework preset: **Next.js** (auto-detected).
3. (Optional) Add env vars — both are public and safe:
   - `NEXT_PUBLIC_SUPABASE_URL`
   - `NEXT_PUBLIC_SUPABASE_ANON_KEY`
   If omitted, the baked-in defaults are used.
4. Deploy. Vercel serves it over HTTPS, so the service worker registers and the
   PWA install prompt appears in desktop/mobile Chrome & Edge.

## PWA

- `public/manifest.webmanifest` + `public/sw.js` (offline app shell) + icons.
- Theme colour `#5B4BE4`. Installable on desktop Chrome/Edge (an "Install app"
  banner appears via `beforeinstallprompt`) and on mobile ("Add to home screen").
- The service worker only registers in production (`npm run start` or Vercel), so
  install/offline behaviour is verified on the deployed site, not `npm run dev`.

## Architecture

- `lib/` — Supabase clients (`@supabase/ssr`), types (ported from the Flutter
  models), data repos + realtime hooks (ported from the Dart data layer),
  `payments.ts` (dues computation) and `reports.ts` (CSV reports), ported verbatim
  so the numbers match the mobile app. `i18n/` holds the en/hi/gu dictionary.
- `components/` — shared UI kit, shell (sidebar + bottom-nav), providers
  (auth/locale/toast), `SupaImage` (signed URLs for private buckets), `PhotoField`
  (client-side image compression).
- `app/` — App Router routes: `(auth)` (login, set-pin, onboarding), `admin/*`,
  `worker/*`. `middleware.ts` refreshes the session and gates protected routes.

Auth is email + 6-digit PIN (Supabase email/password where the password IS the
PIN), identical to the mobile app. Workers never see money — enforced by RLS and
mirrored in the UI.

See `../docs/superpowers/specs/2026-11-28-web-app-design.md` for the design/plan.
