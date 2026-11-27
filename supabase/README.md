# Supabase backend

`schema.sql` is applied to project **idbqhzvezfqzgiusfrdl**.

**Tables:** workshops, profiles, workers, worker_private, patterns, lots,
lot_groups, lot_lines, payments, activity_log.
**Storage buckets:** lot-photos, worker-photos, payment-slips.
**Row-level security:** Admin = full; Worker = own stage only; patterns &
payments are admin-only; Aadhaar/alt-mobile isolated in `worker_private`.
Challan and design numbers are unique per workshop; lot numbers auto-increment.

## Apply / re-apply
Paste `schema.sql` into the Supabase **SQL editor**, or run it over a direct
Postgres connection with the `pg` client (DB password via env, never committed):

```
DBPASS=***  node apply_schema.js schema.sql
```

`seed.sql` inserts one workshop row to start from.
