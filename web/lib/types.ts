/**
 * Domain types ported from app/lib/models/*.dart. Field names are camelCase in
 * TS; the DB uses snake_case (handled in parse/serialize). Derived getters
 * (q2/q3/q4, effectiveQty, isPending, due, signed) match the Dart exactly so the
 * web shows the same numbers as the mobile app.
 */

// ----------------------------- safe parse helpers ---------------------------
export function asNum(v: unknown): number {
  if (typeof v === 'number') return v;
  const n = Number(v ?? '');
  return Number.isFinite(n) ? n : 0;
}
export function asInt(v: unknown): number {
  return Math.trunc(asNum(v));
}
export function asDate(v: unknown): Date | null {
  if (v == null) return null;
  const d = new Date(v as string);
  return isNaN(d.getTime()) ? null : d;
}
export function asStringList(v: unknown): string[] {
  return Array.isArray(v) ? v.map((e) => `${e}`) : [];
}
export function asRates(v: unknown): Record<string, number> {
  if (v && typeof v === 'object' && !Array.isArray(v)) {
    const out: Record<string, number> = {};
    for (const [k, val] of Object.entries(v as Record<string, unknown>)) out[k] = asNum(val);
    return out;
  }
  return {};
}

// ----------------------------------- enums ----------------------------------
// Jobbers (stitching/trimming/packing) do the hand-work at a stage. "Incharge"
// roles (stitch/trim/pack) are team members who assign jobbers + approve work.
// qc = a team action; cutting = create-lots access.
export type AppRole =
  | 'admin'
  | 'cutting'
  | 'stitching'
  | 'qc'
  | 'trimming'
  | 'packing'
  | 'stitch_incharge'
  | 'trim_incharge'
  | 'pack_incharge'
  | 'shop'
  | 'shop_manager'
  | 'sample_approver'
  | 'viewer';
export const APP_ROLES: AppRole[] = [
  'admin',
  'cutting',
  'stitching',
  'qc',
  'trimming',
  'packing',
  'stitch_incharge',
  'trim_incharge',
  'pack_incharge',
  'shop',
  'shop_manager',
  'sample_approver',
  'viewer',
];
export const appRoleLabel: Record<AppRole, string> = {
  admin: 'Admin',
  cutting: 'Cutting manager (create lots)',
  stitching: 'Stitching worker',
  qc: 'QC manager',
  trimming: 'Trimming worker',
  packing: 'Packing worker',
  stitch_incharge: 'Stitching manager',
  trim_incharge: 'Trimming manager',
  pack_incharge: 'Packing manager',
  shop: 'Shop admin (full access)',
  shop_manager: 'Shop manager',
  sample_approver: 'Sample approver',
  viewer: 'View only',
};
/** Managers assign work + approve; they never see money. */
export function isManagerRole(r: AppRole): boolean {
  return r === 'cutting' || r === 'qc' || r === 'stitch_incharge' || r === 'trim_incharge' || r === 'pack_incharge';
}
export function appRoleFromDb(s?: string | null): AppRole | null {
  return (APP_ROLES as string[]).includes(s ?? '') ? (s as AppRole) : null;
}

/** A jobber role does the hand-work at this stage (submits pieces). */
export function jobberStage(r: AppRole): number | null {
  return r === 'stitching' ? 1 : r === 'trimming' ? 3 : r === 'packing' ? 4 : null;
}
/** An incharge role assigns jobbers to + approves this work stage. */
export function inchargeStage(r: AppRole): number | null {
  return r === 'stitch_incharge' ? 1 : r === 'trim_incharge' ? 3 : r === 'pack_incharge' ? 4 : null;
}
export const isJobberRole = (r: AppRole) => jobberStage(r) != null;
export const isInchargeRole = (r: AppRole) => inchargeStage(r) != null;

export type WorkType = 'cut' | 'top' | 'pant' | 'trim' | 'qc' | 'iron';
export const WORK_TYPES: WorkType[] = ['cut', 'top', 'pant', 'trim', 'qc', 'iron'];
export const workTypeLabel: Record<WorkType, string> = {
  cut: 'Cutting',
  top: 'Top stitching',
  pant: 'Pant stitching',
  trim: 'Thread trimming',
  qc: 'QC',
  iron: 'Ironing & packing',
};
export function workTypeFromDb(s?: string | null): WorkType | null {
  return (WORK_TYPES as string[]).includes(s ?? '') ? (s as WorkType) : null;
}

export type GarmentType = 'top' | 'pant';
export const garmentLabel: Record<GarmentType, string> = { top: 'Tops', pant: 'Pants' };
export function garmentFromDb(s?: string | null): GarmentType {
  return s === 'pant' ? 'pant' : 'top';
}

export type PayMode = 'cash' | 'upi' | 'other';
export const payModeLabel: Record<PayMode, string> = { cash: 'Cash', upi: 'UPI', other: 'Other' };
export function payModeFromDb(s?: string | null): PayMode {
  return (['cash', 'upi', 'other'] as string[]).includes(s ?? '') ? (s as PayMode) : 'cash';
}

// --------------------------------- Workshop ---------------------------------
export interface Workshop {
  id: string;
  name: string;
  logoUrl: string | null;
  maxActiveLots: number; // lots one worker may hold at once (patch-036)
}
export function parseWorkshop(m: Record<string, any>): Workshop {
  return {
    id: m.id,
    name: m.name ?? '',
    logoUrl: m.logo_url ?? null,
    maxActiveLots: Number(m.max_active_lots ?? 2),
  };
}

// --------------------------------- Profile ----------------------------------
export interface Profile {
  id: string;
  workshopId: string | null;
  fullName: string;
  role: AppRole | null; // primary role (used for shell routing)
  roles: AppRole[]; // full set of accesses a person holds (patch-013)
  roleRequested: AppRole | null;
  language: string; // en | hi | gu
  status: string; // pending | active | removed
  photoUrl: string | null;
  mobile: string | null;
  altMobile: string | null;
  alterNo: string | null; // profiles.alter_no (unique employee ID)
  mustResetPin: boolean;
}
export function parseProfile(m: Record<string, any>): Profile {
  const single = appRoleFromDb(m.role);
  const parsed = Array.isArray(m.roles)
    ? (m.roles.map((e: unknown) => appRoleFromDb(`${e}`)).filter(Boolean) as AppRole[])
    : [];
  const roles: AppRole[] = parsed.length ? parsed : single ? [single] : [];
  return {
    id: m.id,
    workshopId: m.workshop_id ?? null,
    fullName: m.full_name ?? '',
    role: single ?? roles[0] ?? null,
    roles,
    roleRequested: appRoleFromDb(m.role_requested),
    language: m.language ?? 'en',
    status: m.status ?? 'pending',
    photoUrl: m.photo_url ?? null,
    mobile: m.mobile ?? null,
    altMobile: m.alt_mobile ?? null,
    alterNo: m.alter_no ?? null,
    mustResetPin: m.must_reset_pin ?? false,
  };
}
export const isAdmin = (p?: Profile | null) =>
  !!p && (p.role === 'admin' || p.roles.includes('admin'));
export const isApproved = (p?: Profile | null) =>
  !!p && (p.role != null || p.roles.length > 0) && p.status !== 'removed';

/** Full set of accesses a person holds (roles[] with a single-role fallback). */
export function roleList(p?: Profile | null): AppRole[] {
  if (!p) return [];
  return p.roles.length ? p.roles : p.role ? [p.role] : [];
}
/** A shop-side role (either the full Shop admin or the limited Shop manager). */
export const isShopRole = (r: AppRole) => r === 'shop' || r === 'shop_manager';
/** Can use the Shop (raw-material) side: admin, a shop role, or a viewer. */
export const canShop = (p?: Profile | null) =>
  isAdmin(p) || roleList(p).some((r) => isShopRole(r) || r === 'viewer');
/** Can use the Factory side: admin, or holds any non-shop role. */
export const canFactory = (p?: Profile | null) =>
  isAdmin(p) || roleList(p).some((r) => !isShopRole(r));
/** Approves cutting samples (admin or the sample-approver role). */
export const isSampleApprover = (p?: Profile | null) =>
  isAdmin(p) || roleList(p).includes('sample_approver');
/** A pure view-only login: holds only the viewer role (admins are never read-only). */
export const readOnly = (p?: Profile | null) => {
  const roles = roleList(p);
  return !isAdmin(p) && roles.length > 0 && roles.every((r) => r === 'viewer');
};
/** Editing existing records (stock inward, rates, patterns…) is admin-only. */
export const canEditData = (p?: Profile | null) => isAdmin(p);
/** Can soft-delete / restore stock inward and outside challans: admin or
 *  Shop manager (not the plain 'shop' role, not viewers). */
export const canDeleteShop = (p?: Profile | null) => isAdmin(p) || roleList(p).includes('shop_manager');
/** Can open Shop Settings (challan series + firm letterhead): workspace admin or
 *  the full 'shop' (Shop admin) role — never the limited Shop manager. */
export const canEditShopSettings = (p?: Profile | null) =>
  isAdmin(p) || roleList(p).includes('shop');
/** Factory landing for this person (admins → /admin, workers → /worker). */
export const factoryHome = (p?: Profile | null) => (isAdmin(p) ? '/admin' : '/worker');

/** Stage a role acts on (null = none, e.g. cutting). Mirrors Dart workerActionStage. */
export function workerActionStage(r?: AppRole | null): number | null {
  switch (r) {
    case 'stitching':
      return 1;
    case 'qc':
      return 2;
    case 'trimming':
      return 3;
    case 'packing':
      return 4;
    default:
      return null;
  }
}

/** All actionable stages across a person's roles (cutting -> none). */
export function workerStages(p?: Profile | null): number[] {
  if (!p) return [];
  const roles = p.roles.length ? p.roles : p.role ? [p.role] : [];
  const set = new Set<number>();
  for (const r of roles) {
    const s = workerActionStage(r);
    if (s != null) set.add(s);
  }
  return [...set].sort((a, b) => a - b);
}

// ---------------------------------- Worker ----------------------------------
export interface Worker {
  id: string;
  workshopId: string;
  userId: string | null;
  fullName: string;
  mobile: string;
  photoUrl: string;
  types: WorkType[];
  email: string | null;
  isActive: boolean;
  alterNo: string | null; // unique employee ID (workers.alter_no)
}
export function parseWorker(m: Record<string, any>): Worker {
  return {
    id: m.id,
    workshopId: m.workshop_id,
    userId: m.user_id ?? null,
    fullName: m.full_name ?? '',
    mobile: m.mobile ?? '',
    photoUrl: m.photo_url ?? '',
    types: ((m.types as unknown[]) ?? []).map((e) => workTypeFromDb(`${e}`)).filter(Boolean) as WorkType[],
    email: m.email ?? null,
    isActive: m.is_active ?? true,
    alterNo: m.alter_no ?? null,
  };
}
export function workerToRow(w: Worker): Record<string, any> {
  return {
    id: w.id,
    workshop_id: w.workshopId,
    user_id: w.userId,
    full_name: w.fullName,
    mobile: w.mobile,
    photo_url: w.photoUrl,
    types: w.types,
    email: w.email,
    is_active: w.isActive,
    alter_no: w.alterNo,
  };
}

export interface WorkerPrivate {
  workerId: string;
  altMobile: string | null;
  aadhaar: string | null;
  rates: Record<string, number>; // keys like 'stitch_top'
}
export function parseWorkerPrivate(m: Record<string, any>): WorkerPrivate {
  return {
    workerId: m.worker_id,
    altMobile: m.alt_mobile ?? null,
    aadhaar: m.aadhaar ?? null,
    rates: asRates(m.rates),
  };
}

// --------------------------------- Pattern ----------------------------------
export interface RatePattern {
  id: string;
  workshopId: string;
  name: string;
  rates: Record<string, number>; // `${dept}_${garment}`
}
export function parsePattern(m: Record<string, any>): RatePattern {
  return { id: m.id, workshopId: m.workshop_id, name: m.name ?? '', rates: asRates(m.rates) };
}
export function patternToRow(p: RatePattern): Record<string, any> {
  return { id: p.id, workshop_id: p.workshopId, name: p.name, rates: p.rates };
}

// ----------------------------------- Lot ------------------------------------
export interface Lot {
  id: string;
  workshopId: string;
  lotNo: number;
  challanNo: string;
  designNo: string;
  masterId: string | null;
  colours: string[];
  photoUrl: string;
  patternTop: string | null;
  patternPant: string | null;
  rates: Record<string, number>;
  invoiceNo: string | null;
  invoicedAt: Date | null;
  closedAt: Date | null;
  createdAt: Date | null;
  sampleRequired: boolean;
  sampleStatus: string; // none | pending | approved
  samplePhotoUrl: string | null;
  sampleAt: Date | null;
  sampleNote: string | null;
}
export function parseLot(m: Record<string, any>): Lot {
  return {
    id: m.id,
    workshopId: m.workshop_id,
    lotNo: asInt(m.lot_no),
    challanNo: m.challan_no ?? '',
    designNo: m.design_no ?? '',
    masterId: m.master_id ?? null,
    colours: asStringList(m.colours),
    photoUrl: m.photo_url ?? '',
    patternTop: m.pattern_top ?? null,
    patternPant: m.pattern_pant ?? null,
    rates: asRates(m.rates),
    invoiceNo: m.invoice_no ?? null,
    invoicedAt: asDate(m.invoiced_at),
    closedAt: asDate(m.closed_at),
    createdAt: asDate(m.created_at),
    sampleRequired: m.sample_required === true,
    sampleStatus: m.sample_status ?? 'none',
    samplePhotoUrl: m.sample_photo_url ?? null,
    sampleAt: asDate(m.sample_at),
    sampleNote: m.sample_note ?? null,
  };
}
export const lotIsClosed = (l: Lot) => l.closedAt != null;
export const sampleBlocked = (l: Lot) => l.sampleRequired && l.sampleStatus !== 'approved';
export const sampleApproved = (l: Lot) => l.sampleStatus === 'approved';

export interface LotGroup {
  id: string;
  lotId: string;
  idx: number;
  colour: string;
  type: GarmentType;
}
export function parseLotGroup(m: Record<string, any>): LotGroup {
  return {
    id: m.id,
    lotId: m.lot_id,
    idx: asInt(m.idx),
    colour: m.colour ?? '',
    type: garmentFromDb(m.type),
  };
}

export interface LotLine {
  id: string;
  lotId: string;
  groupId: string;
  idx: number;
  size: string;
  qty: number;
  stage: number; // 0..5
  jobberId: string | null;
  qcBy: string | null;
  trimmerId: string | null;
  packerId: string | null;
  recvStitch: number | null;
  reasonStitch: string | null;
  recvTrim: number | null;
  reasonTrim: string | null;
  recvIron: number | null;
  reasonIron: string | null;
  ts: Record<string, any>;
  photos: Record<string, any>; // stage -> storage path
  pendingQty: number | null;
  pendingReason: string | null;
  pendingPhoto: string | null;
  pendingAt: Date | null;
  // ---- derived (match lot.dart getters) ----
  readonly q2: number;
  readonly q3: number;
  readonly q4: number;
  readonly currentQty: number;
  readonly effectiveQty: number;
  readonly shortStitch: number;
  readonly isPending: boolean;
}
export function parseLotLine(m: Record<string, any>): LotLine {
  const qty = asInt(m.qty);
  const stage = asInt(m.stage);
  const recvStitch = m.recv_stitch == null ? null : asInt(m.recv_stitch);
  const recvTrim = m.recv_trim == null ? null : asInt(m.recv_trim);
  const recvIron = m.recv_iron == null ? null : asInt(m.recv_iron);
  const pendingQty = m.pending_qty == null ? null : asInt(m.pending_qty);
  const q2 = recvStitch ?? qty;
  const q3 = recvTrim ?? q2;
  const q4 = recvIron ?? q3;
  const currentQty = stage >= 5 ? q4 : stage === 4 ? q3 : q2;
  return {
    id: m.id,
    lotId: m.lot_id,
    groupId: m.group_id,
    idx: asInt(m.idx),
    size: m.size ?? '',
    qty,
    stage,
    jobberId: m.jobber_id ?? null,
    qcBy: m.qc_by ?? null,
    trimmerId: m.trimmer_id ?? null,
    packerId: m.packer_id ?? null,
    recvStitch,
    reasonStitch: m.reason_stitch ?? null,
    recvTrim,
    reasonTrim: m.reason_trim ?? null,
    recvIron,
    reasonIron: m.reason_iron ?? null,
    ts: (m.ts as Record<string, any>) ?? {},
    photos: (m.photos as Record<string, any>) ?? {},
    pendingQty,
    pendingReason: m.pending_reason ?? null,
    pendingPhoto: m.pending_photo ?? null,
    pendingAt: asDate(m.pending_at),
    q2,
    q3,
    q4,
    currentQty,
    effectiveQty: stage >= 2 ? currentQty : qty,
    shortStitch: recvStitch != null && recvStitch < qty ? qty - recvStitch : 0,
    isPending: pendingQty != null,
  };
}

// --------------------------- Lot draft (create) -----------------------------
export interface LotDraftGroup {
  colour: string;
  type: GarmentType;
  sizes: Record<string, number>;
}
export interface LotDraft {
  challanNo: string;
  designNo: string;
  masterId: string;
  colours: string[];
  photoUrl: string;
  patternTop: string | null;
  patternPant: string | null;
  groups: LotDraftGroup[];
}

// --------------------------------- Payment ----------------------------------
export interface PayItem {
  lotId: string;
  lotNo: number;
  workerId: string;
  payeeName: string;
  payKey: string;
  kind: string;
  category: string; // top | pant | trim | press | cut
  pieces: number;
  amount: number;
  paid: number;
  calc: string | null;
}
export function payItemDue(it: PayItem): number {
  const d = it.amount - it.paid;
  return d <= 0 ? 0 : Math.round(d * 100) / 100;
}

export interface Payment {
  id: string;
  workshopId: string;
  lotId: string | null;
  workerId: string | null;
  payKey: string;
  kind: string;
  amount: number;
  mode: PayMode;
  slipUrl: string | null;
  note: string | null;
  paidAt: Date | null;
}
export function parsePayment(m: Record<string, any>): Payment {
  return {
    id: m.id,
    workshopId: m.workshop_id,
    lotId: m.lot_id ?? null,
    workerId: m.worker_id ?? null,
    payKey: m.pay_key ?? '',
    kind: m.kind ?? '',
    amount: asNum(m.amount),
    mode: payModeFromDb(m.mode),
    slipUrl: m.slip_url ?? null,
    note: m.note ?? null,
    paidAt: asDate(m.paid_at),
  };
}

// --------------------------------- Advance ----------------------------------
export interface Advance {
  id: string;
  workerId: string;
  amount: number;
  kind: string; // given | repaid
  note: string | null;
  createdAt: Date | null;
}
export function parseAdvance(m: Record<string, any>): Advance {
  return {
    id: m.id,
    workerId: m.worker_id,
    amount: asNum(m.amount),
    kind: m.kind ?? 'given',
    note: m.note ?? null,
    createdAt: asDate(m.created_at),
  };
}
export const advanceSigned = (a: Advance) => (a.kind === 'given' ? a.amount : -a.amount);

// ------------------------------- ActivityEvent ------------------------------
export interface ActivityEvent {
  id: number;
  lotId: string | null;
  actorId: string | null;
  event: string;
  isFin: boolean;
  createdAt: Date | null;
}
export function parseActivity(m: Record<string, any>): ActivityEvent {
  return {
    id: asInt(m.id),
    lotId: m.lot_id ?? null,
    actorId: m.actor_id ?? null,
    event: m.event ?? '',
    isFin: m.is_fin ?? false,
    createdAt: asDate(m.created_at),
  };
}
