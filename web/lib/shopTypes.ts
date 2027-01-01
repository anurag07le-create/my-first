/**
 * Shop (raw-material / cloth) + Expenses domain types. Mirrors the shared
 * Supabase tables (fabric_types, raw_jobbers, raw_inward, raw_lots, raw_challan,
 * raw_challan_line, shop_settings, expenses). Field names are camelCase in TS;
 * the DB uses snake_case (handled in parse/serialize), matching lib/types.ts.
 */
import { asDate, asInt, asNum } from '@/lib/types';

export type FabricCat = 'top' | 'bottom';
export const FABRIC_CATS: FabricCat[] = ['top', 'bottom'];
export const fabricCatLabel: Record<FabricCat, string> = { top: 'Top', bottom: 'Bottom' };
export function fabricCatFromDb(s?: string | null): FabricCat {
  return s === 'bottom' ? 'bottom' : 'top';
}

/** Sizes are always [M, L, XL, XXL]. */
export const SIZE_LABELS = ['M', 'L', 'XL', 'XXL'] as const;
export function asIntList(v: unknown): number[] {
  return Array.isArray(v) ? v.map((e) => asInt(e)) : [];
}
export function asNumList(v: unknown): number[] {
  return Array.isArray(v) ? v.map((e) => asNum(e)) : [];
}
/** Pad/truncate a size array to exactly 4 entries. */
export function sizes4(v: unknown): number[] {
  const a = asIntList(v);
  return [a[0] ?? 0, a[1] ?? 0, a[2] ?? 0, a[3] ?? 0];
}

// -------------------------------- CutPattern --------------------------------
export interface CutPattern {
  id: string;
  name: string;
  topCut: number | null;
  bottomCut: number | null;
}
export function parseCutPattern(m: Record<string, any>): CutPattern {
  return {
    id: m.id,
    name: m.name ?? '',
    topCut: m.top_cut == null ? null : Number(m.top_cut),
    bottomCut: m.bottom_cut == null ? null : Number(m.bottom_cut),
  };
}

// -------------------------------- FabricType --------------------------------
export interface FabricType {
  id: string;
  workshopId: string;
  name: string;
  cat: FabricCat;
  avgCut: number | null; // average cut, m/pc (the "cut pattern")
}
export function parseFabricType(m: Record<string, any>): FabricType {
  return {
    id: m.id,
    workshopId: m.workshop_id,
    name: m.name ?? '',
    cat: fabricCatFromDb(m.cat),
    avgCut: m.avg_cut == null ? null : Number(m.avg_cut),
  };
}

// -------------------------------- RawJobber ---------------------------------
export interface RawJobber {
  id: string;
  workshopId: string;
  name: string;
  gst: string;
  mobile: string;
}
export function parseRawJobber(m: Record<string, any>): RawJobber {
  return {
    id: m.id,
    workshopId: m.workshop_id,
    name: m.name ?? '',
    gst: m.gst ?? '',
    mobile: m.mobile ?? '',
  };
}

// -------------------------------- RawInward ---------------------------------
export interface RawInward {
  id: string;
  workshopId: string;
  inwDate: Date | null;
  party: string;
  partyChallanNo: string;
  partyBillNo: string;
  billDate: Date | null;
  fabricTypeId: string | null;
  photoUrl: string | null;
  createdBy: string | null;
}
export function parseRawInward(m: Record<string, any>): RawInward {
  return {
    id: m.id,
    workshopId: m.workshop_id,
    inwDate: asDate(m.inw_date),
    party: m.party ?? '',
    partyChallanNo: m.party_challan_no ?? '',
    partyBillNo: m.party_bill_no ?? '',
    billDate: asDate(m.bill_date),
    fabricTypeId: m.fabric_type_id ?? null,
    photoUrl: m.photo_url ?? null,
    createdBy: m.created_by ?? null,
  };
}

// --------------------------------- RawLot -----------------------------------
export interface RawLot {
  id: string;
  inwardId: string;
  workshopId: string;
  colour: string;
  metres: number;
  rolls: number[];
}
export function parseRawLot(m: Record<string, any>): RawLot {
  return {
    id: m.id,
    inwardId: m.inward_id,
    workshopId: m.workshop_id,
    colour: m.colour ?? '',
    metres: asNum(m.metres),
    rolls: asNumList(m.rolls),
  };
}

// -------------------------------- RawChallan --------------------------------
export type JobType = 'outside' | 'factory' | 'pending';
export interface RawChallan {
  id: string;
  workshopId: string;
  challanNo: string;
  designNo: string;
  chDate: Date | null;
  returnDate: Date | null;
  jobType: JobType;
  cuttingType: string;
  jobberId: string | null;
  topCut: number | null;
  bottomCut: number | null;
  astar: string;
  lengthInch: number | null;
  factoryLotNo: number | null;
  recvDate: Date | null;
  recvNote: string;
  /** Received goods or a created factory lot closes the challan. */
  closed: boolean;
  /** Factory lot created from this challan (null for outside jobs). */
  lotId: string | null;
  /** Optional challan photo (path in the 'lot-photos' bucket). */
  photoUrl: string | null;
  createdBy: string | null;
}
export function parseRawChallan(m: Record<string, any>): RawChallan {
  return {
    id: m.id,
    workshopId: m.workshop_id,
    challanNo: m.challan_no ?? '',
    designNo: m.design_no ?? '',
    chDate: asDate(m.ch_date),
    returnDate: asDate(m.return_date),
    jobType: m.job_type === 'factory' ? 'factory' : 'outside',
    cuttingType: m.cutting_type ?? '',
    jobberId: m.jobber_id ?? null,
    topCut: m.top_cut == null ? null : asNum(m.top_cut),
    bottomCut: m.bottom_cut == null ? null : asNum(m.bottom_cut),
    astar: m.astar ?? '',
    lengthInch: m.length_inch == null ? null : asNum(m.length_inch),
    factoryLotNo: m.factory_lot_no == null ? null : asInt(m.factory_lot_no),
    recvDate: asDate(m.recv_date),
    recvNote: m.recv_note ?? '',
    closed: m.closed === true,
    lotId: m.lot_id ?? null,
    photoUrl: m.photo_url ?? null,
    createdBy: m.created_by ?? null,
  };
}

// ------------------------------ RawChallanLine ------------------------------
export interface RawChallanLine {
  id: string;
  challanId: string;
  rawLotId: string | null;
  workshopId: string;
  colour: string;
  cat: FabricCat;
  metresUsed: number;
  metresPerPiece: number;
  sizes: number[]; // [M, L, XL, XXL]
  pieces: number;
  leftM: number;
  recvSizes: number[] | null; // [M, L, XL, XXL] or null until received
}
export function parseRawChallanLine(m: Record<string, any>): RawChallanLine {
  return {
    id: m.id,
    challanId: m.challan_id,
    rawLotId: m.raw_lot_id ?? null,
    workshopId: m.workshop_id,
    colour: m.colour ?? '',
    cat: fabricCatFromDb(m.cat),
    metresUsed: asNum(m.metres_used),
    metresPerPiece: asNum(m.metres_per_piece),
    sizes: sizes4(m.sizes),
    pieces: asInt(m.pieces),
    leftM: asNum(m.left_m),
    recvSizes: m.recv_sizes == null ? null : sizes4(m.recv_sizes),
  };
}

// ------------------------------- ShopSettings -------------------------------
export interface ShopSettings {
  workshopId: string;
  firm: string;
  address: string;
  firmGst: string;
  firmMobile: string;
  terms: string;
  /** Next challan number in the auto series (shop_settings.challan_next). */
  challanNext: number;
}
export function parseShopSettings(m: Record<string, any>): ShopSettings {
  return {
    workshopId: m.workshop_id,
    firm: m.firm ?? '',
    address: m.address ?? '',
    firmGst: m.firm_gst ?? '',
    firmMobile: m.firm_mobile ?? '',
    terms: m.terms ?? '',
    challanNext: m.challan_next == null ? 1 : asInt(m.challan_next),
  };
}

// --------------------------------- Expense ----------------------------------
export type ExpenseKind = 'vendor' | 'rent' | 'electricity' | 'salary' | 'other';
export const EXPENSE_KINDS: ExpenseKind[] = ['vendor', 'rent', 'electricity', 'salary', 'other'];
export const expenseKindLabel: Record<ExpenseKind, string> = {
  vendor: 'Vendor bill',
  rent: 'Rent',
  electricity: 'Light / Electricity',
  salary: 'Manager salary',
  other: 'Other',
};
export function expenseKindFromDb(s?: string | null): ExpenseKind {
  return (EXPENSE_KINDS as string[]).includes(s ?? '') ? (s as ExpenseKind) : 'other';
}
export interface Expense {
  id: string;
  workshopId: string;
  kind: ExpenseKind;
  amount: number;
  payee: string;
  workerId: string | null;
  period: string;
  note: string;
  billNo: string;
  spentOn: Date | null;
  createdBy: string | null;
}
export function parseExpense(m: Record<string, any>): Expense {
  return {
    id: m.id,
    workshopId: m.workshop_id,
    kind: expenseKindFromDb(m.kind),
    amount: asNum(m.amount),
    payee: m.payee ?? '',
    workerId: m.worker_id ?? null,
    period: m.period ?? '',
    note: m.note ?? '',
    billNo: m.bill_no ?? '',
    spentOn: asDate(m.spent_on),
    createdBy: m.created_by ?? null,
  };
}

// ------------------------------- calculations -------------------------------
/** round to 2 decimals (matches the Dart cutting calculator). */
export function round2(n: number): number {
  return Math.round(n * 100) / 100;
}

export interface CutResult {
  total: number;
  sizes: number[]; // [M, L, XL, XXL]
  used: number;
  left: number;
}
/**
 * Cutting calculator for one colour lot. The lot balance is first capped at an
 * optional `useMetres` (blank = use the whole lot); total = floor(cap / perPiece)
 * and pieces split as evenly as possible across M/L/XL/XXL (earlier sizes get
 * the remainder). `used`/`left` are measured against the FULL balance, so left =
 * balance − used. Mirrors the app's cutPlan exactly (incl. the 1e-9 epsilon).
 */
export function cutFor(balance: number, perPiece: number, useMetres?: number | null): CutResult {
  if (!(perPiece > 0)) {
    return { total: 0, sizes: [0, 0, 0, 0], used: 0, left: round2(balance) };
  }
  let b = balance;
  if (useMetres != null && useMetres < balance) b = useMetres < 0 ? 0 : useMetres;
  if (!(b > 0)) {
    return { total: 0, sizes: [0, 0, 0, 0], used: 0, left: round2(balance) };
  }
  const total = Math.floor(b / perPiece + 1e-9);
  const per = Math.floor(total / 4);
  const x = total % 4;
  const sizes = [0, 1, 2, 3].map((i) => per + (i < x ? 1 : 0));
  const used = round2(total * perPiece);
  const left = round2(balance - used);
  return { total, sizes, used, left };
}

/** Default metres-per-piece by category (Top 1.40, Bottom 1.45). */
export const DEFAULT_PER_PIECE: Record<FabricCat, number> = { top: 1.4, bottom: 1.45 };
