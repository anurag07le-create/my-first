# My First — stitching-unit production & payment app

An Android app (Flutter) + Supabase backend for running a garment stitching unit:
every lot tracked from **cutting → stitching → QC → trimming → packing**, with
shortage tracking, rate patterns, payments, reports, mandatory lot/worker photos,
and secure **Admin / Worker** roles — in **English · हिंदी · ગુજરાતી**.

## Status
- ✅ **Supabase backend live** — schema, row-level security, storage buckets.
- ⏳ **Flutter app** — in build.
- ⏳ **APK** — via GitHub Actions CI.

## Structure
| Path | What |
|---|---|
| `app/` | Flutter application (Dart, Material 3) |
| `supabase/` | Database schema & seed (`schema.sql`, `seed.sql`) |
| `.github/workflows/` | CI that builds the Android APK |

## Build (CI)
Push to GitHub; the **Build Android APK** workflow compiles `app/` and uploads
`app-release.apk` as a downloadable artifact. Add repo secrets `SUPABASE_URL`
and `SUPABASE_ANON_KEY` (the publishable key).

## Security
- The app uses **only the publishable (anon) key**; row-level security enforces
  that each worker sees only their own stage and never money or other workers' pay.
- Service/secret keys and the database password are **never** committed, and
  should be rotated after setup.

## Stack
Flutter (Material 3) · Supabase (Postgres + Auth + Storage + Realtime) · offline-first.
