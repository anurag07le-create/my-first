# My First — Web App Design & Build Plan

**Date:** 2026-11-28
**Branch:** `claude/web-app-011133`
**Scope:** A production Next.js web app in `web/` with full feature parity to the
"My First" Flutter mobile app (`app/`), SaaS quality, fully responsive (phone
~375px + laptop), installable PWA, English/Hindi/Gujarati. Same live Supabase
backend — **no new backend**. Do not touch `app/` or `supabase/`.

---

## Intent & why

The mobile app runs a garment stitching workshop: admins manage lots through the
cutting → stitching → QC → trimming → packing pipeline, assign workers, approve
submitted pieces, compute & record pay, track advances, and run reports; workers
see only their own stage and never see money. The owner wants the exact same
product on the web — usable on a laptop (big tables, sidebar) and on a phone
(cards, bottom nav) — as an installable PWA, so the workshop can be run from a
desktop and shared as a link. The product is already fully defined by the mobile
app; this is a faithful re-platforming, not a redesign.

## Goals

- **Feature parity** with the Flutter app, screen for screen (auth, admin suite,
  worker suite) against the same Supabase project and RLS.
- **SaaS-quality** UI that ports the mobile brand exactly (indigo #5B4BE4,
  gradients, Plus Jakarta Sans headings + Inter body).
- **Responsive**: sidebar + data tables on laptop; bottom-nav + cards on phone.
- **Installable PWA**: manifest, service worker, offline shell, theme #5B4BE4.
- **Trilingual** (en/hi/gu) reusing the mobile dictionary 1:1.
- Runs locally with `npm run dev` against the live backend; deployable to Vercel.

## Non-goals / anti-goals

- No backend/schema/RLS changes. Web is a pure client of the existing Supabase.
- No change to the Flutter app or `supabase/` SQL (read-only reference).
- Not a visual redesign — it must read as the same product, not a new brand. (The
  Pucho org design-system skills are **not** used; the mobile tokens are the
  source of truth.)
- No feature creep beyond the mobile app's behaviour.

## Constraints

- Auth is **email + 6-digit PIN** = Supabase email/password (password IS the PIN).
  Server RPCs already exist: `public_signup`, `admin_create_user`,
  `admin_reset_pin`, `clear_must_reset`. Profiles carry `role`, `role_requested`,
  `status`, `must_reset_pin`, `language`.
- Storage buckets (`lot-photos`, `worker-photos`, `payment-slips`) are **private**;
  display via on-demand signed URLs (mirror the Flutter `SupaImage`).
- Money is hidden from workers — enforced by RLS (patterns/payments admin-only),
  mirrored in UI. Only admins approve submissions / advance stages.
- Publishable anon key is public and safe in the client (`NEXT_PUBLIC_*`), with a
  hardcoded fallback mirroring `app/lib/core/env.dart` so dev runs out of the box.

## Approaches considered

1. **Server-Components-first (SSR data fetching, server actions).** Clean auth via
   `@supabase/ssr`, but the mobile app is built on live `.stream()` subscriptions
   (lots, lines, approvals update in real time across admin devices). Recreating
   that with SSR means heavy revalidation plumbing and loses the live feel.
2. **Client-data-first with realtime, cookie-based session only for route
   gating (CHOSEN).** `@supabase/ssr` provides a browser client (cookie-backed
   session) + middleware that refreshes the session and gates `/admin` and
   `/worker`. All data goes through thin client hooks that mirror
   `providers.dart` 1:1 (initial fetch + Supabase realtime channel). This keeps
   parity with the mobile streams, keeps business logic (`computeDues`, reports,
   stage transitions) a direct port, and is the smallest conceptual gap for the
   team to maintain.
3. **Add TanStack Query / Redux.** Rejected as over-engineering: the Riverpod
   providers map cleanly to a dozen small hooks; an extra cache layer adds
   complexity without parity benefit.

**Decision:** Approach 2. Next.js 14 App Router + TypeScript + Tailwind CSS;
`@supabase/supabase-js` + `@supabase/ssr`; custom realtime hooks; hand-rolled PWA.

## Key how-it-gets-made decisions (my calls)

- **Stack:** Next.js 14 (App Router) · TypeScript · Tailwind CSS · `@supabase/ssr`.
- **Design tokens:** port `tokens.dart` + `theme.dart` into Tailwind theme + CSS
  variables (light/dark), fonts via `next/font/google` (Plus Jakarta Sans + Inter).
- **i18n:** port `kTranslations` to `lib/i18n/translations.ts`; a `LocaleProvider`
  + `useT()` hook; English string is the key, fallback to English; locale persisted
  to `localStorage` and synced to `profiles.language`.
- **Data layer:** `lib/types.ts` (ports of models incl. derived getters
  q2/q3/q4/effectiveQty/isPending/due/signed and `asNum/asRates/...`),
  `lib/db/*` repositories (direct ports of the Dart repos), and
  `lib/hooks/*` realtime hooks (ports of the providers).
- **Business logic:** `computeDues`, the 12 report builders + CSV (UTF-8 BOM), and
  all stage transitions ported verbatim from `payments_repo`, `reports_repo`,
  `lots_repo` so numbers match the mobile app exactly.
- **PWA:** hand-rolled `public/manifest.webmanifest` + `public/sw.js` (offline app
  shell, stale-while-revalidate for static assets, network-first for Supabase),
  registered client-side. Icons generated at #5B4BE4. (Hand-rolled over `next-pwa`
  for App Router compatibility.)
- **Images:** `<input type=file>` + client compression → upload to the same
  private buckets; a `SupaImage` component resolving cached signed URLs.
- **PDFs** (job card / challan / bill): client-side via `jspdf` from the lot data,
  matching the mobile PDFs' content.
- **Charts** (analytics): `recharts`.
- **ui-ux-pro-max skill** is **not installed** in this environment; I apply its
  intent (hierarchy, spacing, motion restraint, accessible contrast) through a
  faithful port of the mobile design system + web craft, rather than blocking.

## Responsive navigation

- **Admin, laptop (≥lg):** persistent left sidebar — Home, Lots, Team, Pay,
  Advances, Rate patterns, Reports, Analytics, Approvals (with pending badge),
  History, Logins & access, Settings. Top bar with workshop name + language +
  sign out. Content uses dense tables.
- **Admin, phone (<lg):** bottom nav Home · Lots · Team · Pay · More (the mobile
  app's exact 5), with a "More" sheet listing the secondary items + Approvals
  badge. Content uses stacked cards.
- **Worker:** sidebar/bottom-nav of My work · My pay · Profile. Money never shown.

## Routing

```
web/app
  (auth)/login            email+PIN, toggle self sign-up
  (auth)/set-pin          forced reset when must_reset_pin
  (auth)/onboarding       role request (pending approval)
  admin/                  layout = AdminShell (sidebar/bottom-nav)
    page.tsx (dashboard), lots, lots/new, lots/[id],
    team, pay, advances, patterns, reports, reports/[key],
    analytics, approvals, history, logins, settings
  worker/                 layout = WorkerShell
    page.tsx (my work), pay, profile
middleware.ts             session refresh + gate /admin,/worker by role
```

## Build sequencing

**Foundation (built by the orchestrating session, Opus) — must exist before any
screen agent runs, since screens depend on it and must not edit it:**
scaffold, env/supabase clients, middleware, tokens/theme/fonts, globals,
`types.ts`, `db/*`, `hooks/*`, business logic (dues/reports/stages), i18n,
auth provider + the 3 auth pages + auth gate, AdminShell + WorkerShell layouts,
and the shared component kit (Card, StatTile, Button/GradientButton, Input,
Select, Chip/StatusPill/StageChip, Dialog, Sheet, DataTable (responsive),
EmptyState, Loading/Error, Toast, SearchBar, Segmented, PhotoField, SupaImage),
plus PWA (manifest/sw/icons).

**Screens (parallel Sonnet subagents, in waves) — each adds only its own route
files + page-local components, reads its specific Flutter screen(s), and reuses
the foundation; none edits shared foundation files:**

- Wave A (core): Dashboard · Lots list + New lot · Lot detail (stage tabs, assign,
  in-lot approvals, rates, invoice/close, PDFs, activity) · Team/People + worker
  form · Pay + Advances.
- Wave B (rest): Patterns · Reports + report view · Analytics · Approvals queue ·
  History · Logins & access · Settings · Worker (my work / my pay / profile).

Commit incrementally on the branch; open a PR at a coherent milestone (foundation
+ Wave A runnable). Message the orchestrator only on a real blocker (missing
schema/RLS detail).

## Done looks like

`cd web && npm run dev` signs in against the live Supabase with email+PIN, renders
all admin + worker screens with real data, is fully responsive, installs as a PWA,
switches language en/hi/gu, and deploys to Vercel.
