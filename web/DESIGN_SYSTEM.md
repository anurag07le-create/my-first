# My First — Design System (SaaS-grade rebuild)

Goal: a visually out-of-the-box, production-grade B2B SaaS UI — not a redesign of
the brand, a re-execution of it at a much higher craft level. Functionality, data
layer and routes are unchanged; this rebuilds the **visual layer** (tokens +
every component + shell + login) behind the SAME component prop APIs so all 15
screens inherit the new look.

Guiding rules (from ui-ux-pro-max): one accent on a neutral base; SVG icons not
emoji; 4.5:1 contrast; visible focus; 44px touch targets; motion conveys meaning
(180–260ms, reduced-motion aware); JetBrains Mono for numbers; no candy
purple→pink gradient wash; consistent spacing + strong type hierarchy.

## 1. Design language: "Refined operator console"

Calm, dense, confident. Near-monochrome neutral canvas; the indigo brand appears
only on primary actions, active nav, focus rings, key figures and the brand mark.
Depth comes from hairline borders + soft layered shadows, not heavy gradients.
Data is first-class: mono numerals, trend chips, sparklines, tidy tables.

## 2. Color tokens (CSS variables, light + dark)

Neutral ramp (zinc-ish, slightly warm). Accent = brand indigo. Semantics muted.

Light:
- `--bg` 250 250 252 (app canvas, near-white warm)
- `--surface` 255 255 255 (cards)
- `--surface-2` 246 247 250 (insets, hover, fields)
- `--surface-3` 240 241 245
- `--line` 229 231 238 (hairline border)
- `--line-strong` 212 215 224
- `--ink` 17 18 28 (primary text, near-black not pure)
- `--ink-2` 71 77 97 (secondary)
- `--muted` 120 126 146 (tertiary / captions)
- `--accent` 91 75 228 (#5B4BE4), `--accent-ink` 255 255 255
- `--accent-soft` 238 236 252 (accent tint bg)
- `--ring` 91 75 228 (focus)

Dark:
- `--bg` 9 9 14 (near-black, not #000)
- `--surface` 21 22 32, `--surface-2` 30 31 44, `--surface-3` 38 40 56
- `--line` 39 41 58, `--line-strong` 54 57 78
- `--ink` 236 237 244, `--ink-2` 176 181 201, `--muted` 128 134 156
- `--accent` 124 108 255 (lightened for contrast), `--accent-soft` 38 34 70

Semantic (both, muted): success `16 185 129`/bg tint, warn `217 119 6`, danger
`225 29 72`, info `37 99 235`. Each with a `-soft` tint for chips.

Expose in Tailwind as `bg/surface/surface-2/line/ink/ink-2/muted/accent/...`
with `<alpha-value>` so opacity utilities work. No raw hex in components.

## 3. Typography

- Display/Headings: **Plus Jakarta Sans** (`--font-head`), weight 600–800, letter-spacing -0.02 to -0.03em.
- Body/UI: **Inter** (`--font-sans`).
- Numbers/IDs/data: **JetBrains Mono** (`--font-mono`), tabular. Used in KPI values, table figures, lot numbers, money, PIN.
- Scale (px / line-height): display 34/1.1, h1 26/1.15, h2 20/1.25, h3 17/1.35, body 14.5/1.55, small 13/1.5, caption 12/1.4, overline 11/1.4 (uppercase, +0.08em tracking).

## 4. Depth, radius, spacing, motion

- Radius: `xs 8, sm 10, md 12, lg 16, xl 20, 2xl 28, pill 999`.
- Shadows (layered, soft): `xs` 0 1 2 /0.04; `sm` 0 2 6 /0.06; `md` 0 8 24 -6 /0.10; `lg` 0 20 48 -12 /0.16; `glow` 0 8 24 accent/0.30 (primary CTA / focus). Borders do most of the separation; shadows are subtle.
- Spacing: 4-based scale; comfortable default (16–24 gutters), dense tables (8–12).
- Motion (framer-motion): durations 0.16–0.26s, ease `[0.22,1,0.36,1]` (easeOutExpo-ish). Patterns: page/section stagger-in (opacity+y 6px), card hover lift (y -2, shadow md), active-nav sliding pill (`layoutId`), segmented sliding thumb (`layoutId`), dialog scale 0.97→1 + fade + backdrop blur-in, sheet slide-up, toast slide/stack, number count-up on KPIs, skeleton shimmer. All gated behind `prefers-reduced-motion`.

## 5. Icons & assets

Replace hand-drawn SVGs with **lucide-react** via a re-export shim at
`components/icons.tsx` (same `IconX` names → lucide components), so all screens
upgrade instantly. Brand mark: a custom monogram (shirt/needle) in a rounded
gradient-less indigo tile. Decorative: subtle dotted-grid / noise texture, radial
accent glow (very low opacity) on hero and empty states only.

## 6. Component inventory (every component, built from scratch)

Each keeps its current public props (backward-compatible) unless noted "new".

Primitives
- `cn` — class merge (keep).
- **Button**: variants `primary` (indigo, subtle top-sheen + glow on hover), `secondary` (surface + hairline), `ghost`, `soft` (accent-soft), `danger`, `outline`; sizes sm/md/lg/icon; `busy` spinner, `icon` slot, `fullWidth`; press scale 0.98; focus ring. 44px min height at md.
- **IconButton** (new): square, ghost/soft, tooltip-ready.
- **Card**: hairline border + shadow-sm; `interactive` → hover lift + shadow-md; `elevated`, `inset`, `flush` variants; optional header/footer slots. Keep `padding` prop.
- **Surface/Panel** (new): sectioning container with optional title row + actions.

Inputs & forms
- **Input**: label + optional icon + clear focus ring + error text + hint; filled (surface-2) style; 44px. Keep props.
- **Textarea**, **Select** (custom chevron, same look). Keep props.
- **PinInput** (new): 6 single-char boxes, auto-advance, paste, masked; mono; used by login/set-pin/change-pin.
- **ChipGroup / Chip** (selectable), **Checkbox**, **Switch** (new), **Field** wrapper (label/hint/error) (new).
- **SearchBar**: icon, clear, ⌘K hint affordance; feeds list filters.

Data display
- **StatTile** (keep API) + **KpiTile** (new): big mono value, label/overline, optional trend chip (▲/▼ %), optional sparkline, accent/semantic tone, hover lift.
- **DataTable**: sticky header, overline column heads, zebra-off + hover row tint, right-aligned numerics (mono), density, `mobileCard` → premium stacked cards; empty slot; optional row actions. Keep props.
- **Badge / StatusPill** (fg/bg keep) + tone variants (success/warn/danger/info/neutral/accent) as the preferred API; **StageChip** (keep).
- **Trend** (new), **ProgressBar** (new, slim, tonal), **Sparkline** (new, inline SVG), **Avatar** (ring, initials fallback, keep), **AvatarGroup** (new).
- **Skeleton** (new) + skeleton variants for card/table/row — replace bare spinners on first load.
- **EmptyState** (keep props) — drawn icon in a soft tile, title, subtitle, action.
- **Spinner / LoadingView / ErrorView** (keep).

Overlays & nav
- **Dialog**: centered modal (desktop) / bottom sheet (phone), backdrop blur-in, scale+fade, focus trap + restore, Esc (blocked while busy), scroll-lock done right. Keep props. **ConfirmDialog** (keep) blocks cancel/esc while busy.
- **Sheet** (new, side/bottom), **DropdownMenu** (new, for user menu / row actions), **Tooltip** (new), **Tabs** (new, underline indicator via layoutId), **Segmented** (keep API, sliding thumb), **Toast** (keep `useToast().show`, restyle: stacked, tonal, icon, progress).
- **PageHeader** (keep) — overline + title + subtitle + actions + optional back.
- **CommandSearch** (new, optional ⌘K palette) — nice-to-have.

## 7. App shell

- **Desktop sidebar** (260px, collapsible to 68px rail): brand lockup; workshop name; grouped nav with overline section labels — Overview (Home), Production (Lots, Approvals, Analytics), People (Team, Logins), Money (Pay, Advances, Rate patterns, Reports), System (History, Settings); active item = soft bg + left accent bar + sliding `layoutId` indicator; collapse toggle; user block (avatar, name, role) → DropdownMenu (language, sign out). Rail shows icons + tooltips.
- **Topbar** (desktop): page title / breadcrumb, global SearchBar (⌘K), Approvals bell w/ count, language, user avatar menu. Subtle sticky blur.
- **Mobile**: top app bar (brand, search, bell) + bottom tab bar (5) with sliding active indicator; "More" = polished sheet grid. Safe-area padding.
- Background: `--bg` with a faint dotted-grid texture; content max-width container.

## 8. Login (rebuilt)

Split-screen. Left panel (≥lg): dark indigo-navy with a subtle animated mesh/grid
+ radial glow, brand mark, headline, 3 feature rows (lucide icon + text), small
footer. Right: centered auth card — overline, title, Segmented Sign in / Create
account, Input(email), **PinInput** (6 boxes) + confirm on signup, primary Button
with loading, inline error near fields, language switch top-right. Framer-motion
staggered entrance. set-pin and onboarding adopt the same card + PinInput.

## 9. Execution order

1. Tokens: `tailwind.config.ts` + `globals.css` (+ JetBrains Mono) + fonts.
2. `components/icons.tsx` → lucide shim (unblocks all screens).
3. Rebuild `components/ui/*` primitives (same APIs) + add new ones.
4. Rebuild `AppShell` + nav + topbar + user menu.
5. Rebuild `login` (+ set-pin, onboarding) with PinInput.
6. Re-skin dashboard with KpiTile/bento + skeletons; pass over lots, lot-detail,
   pay, worker home for new patterns; fix the 3 review bugs
   (PayDialog partial-failure, WorkerForm private wipe, lot-detail upload catch).
7. Dispatch Sonnet agents to polish remaining screens to the new kit if needed.
8. Verify (build + browser at 375/768/1024/1440) + commit + report.

## 10. Accessibility checklist (per screen)

Contrast ≥4.5:1; visible focus ring on every interactive; 44px targets; labels on
inputs; errors beside fields; keyboard nav + Esc on overlays; `prefers-reduced-motion`
disables non-essential motion; chips/badges wrap; tested at 375/768/1024/1440.
