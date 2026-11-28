# My First web — foundation API (read before building any screen)

You are building ONE screen (or a small group) of a Next.js 14 (App Router, TS,
Tailwind) web app that mirrors the Flutter app in `app/`, on the SAME Supabase
backend. Build to SaaS quality, fully responsive (phone ~375px AND laptop), and
trilingual. **Only add/edit files in your assigned `app/...` route folder** (you
may add page-local components/helpers there). **Do NOT modify** anything under
`web/lib`, `web/components/ui`, `web/components/shell`, `web/components/providers`,
`web/components/icons.tsx`, `web/components/SupaImage.tsx`,
`web/components/PhotoField.tsx`, `web/app/layout.tsx`, or the auth pages — those
are the shared foundation. Do not run `npm run build` or `tsc` (the parent
validates and may be running in parallel). Do not touch `app/` (Flutter) or
`supabase/` — read them only.

Working dir: `D:/Pucho OS Builds/my-first/.claude/worktrees/web-app-011133/web`.
Flutter source to read for exact behaviour:
`D:/Pucho OS Builds/my-first/app/lib/...`.

## Conventions
- Every user-facing string goes through `t()`: `const t = useT()` from
  `@/lib/i18n/context`, then `t('Save')`. The English string IS the key (hi/gu
  dictionaries already cover the mobile strings). Keep new strings in English.
- Money via `money(n)` from `@/lib/format` (₹ Indian grouping). Also `dateShort`,
  `dateOnly`, `lotLabel(n)` (pads to 001), `numStr`.
- Amounts/rates/payments are **admin-only** and must never render on worker screens.
- Responsive: desktop = tables/sidebars, phone = cards/stacked. Use `DataTable`
  with a `mobileCard` render for list screens. Tailwind `lg:` is the desktop
  breakpoint used by the shell.
- Brand: primary `#5B4BE4`; use the UI kit (don't hand-roll buttons/inputs).
- Toggle confirmations/forms with `Dialog`/`ConfirmDialog`. Feedback via
  `useToast().show(msg, { error })`.
- Each `app/admin/<x>/page.tsx` is already rendered inside the admin shell (nav +
  header chrome). Just render the page body; start with `<PageHeader title=.../>`.
  Mark pages `'use client'` (they use hooks).

## UI kit (`@/components/ui/*`, `@/components/*`)
- `Button` props: `variant` 'primary'|'gradient'|'outline'|'ghost'|'danger',
  `size` 'sm'|'md'|'lg', `busy`, `icon`, `fullWidth`.
- `Card` (`interactive`, `padding`), `SectionTitle`.
- `StatTile({label,value,color?,icon?})` — dashboard tiles.
- `Badge`: `StatusPill({children,fg,bg})`, `StageChip({stage})`, `CountBadge({count})`.
- `Input`, `Textarea` ({label,error,icon,hint}); `Select({label,options:{value,label}[],placeholder})`.
- `SearchBar({value,onChange,placeholder})`.
- `Segmented({value,onChange,options:{value,label}[]})`, `ChipGroup({selected,onToggle,options})`.
- `Dialog({open,onClose,title,footer,size})`, `ConfirmDialog({open,onClose,onConfirm,title,message,confirmLabel,danger,busy})`.
- `DataTable<T>({columns,rows,keyFn,onRowClick?,mobileCard?,empty?})`; `Column<T>` =
  `{key,header,render:(row)=>node,align?,className?,hideOnMobile?}`. With
  `mobileCard`, renders a table ≥lg and your cards on phone.
- `EmptyState({icon?,title,subtitle?,action?})`, `LoadingView`, `ErrorView({message,onRetry})`, `Spinner`.
- `PageHeader({title,subtitle?,actions?,back?})`.
- `Avatar({path,name,size})` — worker photo (worker bucket) with initials fallback.
- `SupaImage({bucket,path,width?,height?,rounded?,fit?})` — resolves signed URLs for
  private buckets. `BUCKETS` = `{lot:'lot-photos',worker:'worker-photos',slip:'payment-slips'}` from `@/lib/db/storage`.
- `PhotoField({label,onPicked:(blob,previewDataUrl)=>void,previewUrl?,required?,error?})` —
  pick + compress; upload the blob via `uploadFile(bucket, blob, path)` from `@/lib/db/storage`.
- Icons: import from `@/components/icons` (e.g. `IconPlus`, `IconTrash`, `IconCheck`,
  `IconChevronRight`, `IconCamera`, `IconDownload`, `IconClock`, ...). All take `{size,className}`.

## Types (`@/lib/types`)
Interfaces + parse fns + enums. Key ones: `Lot` (lotIsClosed(l)), `LotGroup`,
`LotLine` (derived: `q2,q3,q4,currentQty,effectiveQty,shortStitch,isPending`),
`Worker`, `WorkerPrivate`, `RatePattern`, `PayItem` (`payItemDue(it)`), `Payment`,
`Advance` (`advanceSigned(a)`), `ActivityEvent`, `Profile` (`isAdmin(p)`).
Enums: `AppRole`/`APP_ROLES`/`appRoleLabel`/`appRoleFromDb`;
`WorkType`/`WORK_TYPES`/`workTypeLabel`; `GarmentType`/`garmentLabel`;
`PayMode`/`payModeLabel`. Parse helpers `asNum/asInt/asRates/...`.
Stages: `@/lib/stages` → `Stage` consts (pending0,stitching1,qc2,trimming3,ironing4,packed5),
`stageLabel(s)`, `stageChipColors(s)`.

## Data hooks (`@/lib/hooks/data`) — realtime, mirror providers.dart
`useLots()`, `useWorkers()`, `usePatterns()`, `useLotLines(lotId)`,
`useLotActivity(lotId)`, `usePendingLines()`, `useAdvances()`,
`useAdvanceBalances()` (workerId→balance), `useWorkerMap()` (id→Worker),
`useLotGroups(lotId)`, `useWorkerPrivate(workerId)`, `useWorkshop()`, `useDues()`.
Each realtime hook returns `{data, loading, error, reload}`; one-shots
(`useLotGroups/useWorkerPrivate/useWorkshop/useDues`) return `{data, loading, error, reload}`.
Current user/profile: `useAuth()` from `@/components/providers/AuthProvider` →
`{session, profile, loading, reloadProfile}`.

## Repos (`@/lib/db/*`) — all async, throw on error
- `auth`: signIn, selfSignUp, setPin, loadProfile, setLanguage(lang), requestRole,
  adminCreateUser({email,pin,role,name,mobile}), adminResetPin(userId),
  clearMustReset, signOut, currentUid().
- `lots`: lotById, lotGroups, logEvent, createLot(draft:LotDraft), setRates(lotId,rates),
  assignStitch(line,workerId,label), changeJobber(line,label),
  recordReceived(line,qty,reason,label,photoPath?), approvePending(line,label),
  rejectPending(line,label), qcApprove(line,label),
  assignWorker(line,'trimmer_id'|'packer_id',workerId,label),
  changeWorker(line,field,label), saveInvoice(lotId,inv), closeLot(lotId), deleteLot(lotId).
- `workers`: allWorkers, upsertWorker(worker,priv?), workerPrivate(id), removeWorker(id).
  Build a `Worker` object (camelCase fields incl. `id` — use `newUuid()` from
  `@/lib/db/storage` for new ones, `workshopId()` from `@/lib/db/workshop`).
- `patterns`: upsertPattern(p), removePattern(id).
- `advances`: giveAdvance(workerId,amount,note), repayAdvance(workerId,amount,note).
- `payments`: computeDues()→PayItem[], markPaid(items,{mode,slipUrl,note}),
  paymentHistory()→Payment[].
- `storage`: uploadFile(bucket,blob,path,contentType?)→path, signedUrl, newUuid, BUCKETS.
- `workshop`: workshopId(), getWorkshop(), setWorkshopName(id,name).

## Pay/dues model (match the mobile exactly)
`computeDues()` yields `PayItem`s per lot per worker per kind (cutting/stitching
top/pant/trimming/ironing). `payItemDue(it)=max(0, amount-paid)`. `markPaid`
records the outstanding due for each selected item. Advance balance per worker =
sum of `advanceSigned`. "Adjust advance" (Half/Full/Custom) on the Pay screen
records a repayment via `repayAdvance`. Workers NEVER see amounts.

## Reports (`@/lib/reports`)
`REPORTS: ReportInfo[]` ({key,title,desc}), `REPORT_GROUPS` ({title,keys[]}),
`TIME_BASED: Set<string>` (keys honouring the date range: 'pay_history','activity').
`reportRows(key, from?, to?) => Promise<string[][]>` (first row = headers).
`toCsv(rows) => string` (UTF-8 BOM). `downloadCsv(filename, csv)` triggers a
browser download (web replaces the mobile "Share CSV" with a download).

## Alter number (employee ID)
`Worker.alterNo` maps to `workers.alter_no`; `Profile.alterNo` maps to
`profiles.alter_no`. Show it where the mobile app does (people/logins lists,
"cut by <master> · #alterNo"). Onboarding/requestRole writes `profiles.alter_no`.

## Stage pipeline (lot_lines.stage)
0 pending → 1 at jobber (stitching) → 2 in QC → 3 at trimming → 4 at packing →
5 packed. Workers submit received pieces (`recordReceived`, sets pending_*); only
admin approves (`approvePending` advances stage) or rejects. QC: `qcApprove`
(2→3). Assign jobber (`assignStitch` 0→1), trimmer/packer (`assignWorker`).
`effectiveQty`/`q2/q3/q4` carry pieces through stages.
