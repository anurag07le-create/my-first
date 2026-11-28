/** Line stages, ported from app/lib/core/stages.dart (lot_lines.stage 0..5). */
export const Stage = {
  pending: 0,
  stitching: 1,
  qc: 2,
  trimming: 3,
  ironing: 4,
  packed: 5,
} as const;

export const stageLabels: Record<number, string> = {
  0: 'Pending',
  1: 'At jobber',
  2: 'In QC',
  3: 'At trimming',
  4: 'At packing',
  5: 'Packed',
};

export function stageLabel(s: number): string {
  return stageLabels[s] ?? '-';
}

/** Colour pair (fg,bg hex) for a stage chip — matches Stage.chipColors. */
export function stageChipColors(s: number): { fg: string; bg: string } {
  // fg darkened for 4.5:1+ contrast on the soft backgrounds.
  if (s >= 5) return { fg: '#047857', bg: '#D1FAE5' }; // success
  if (s === 0) return { fg: '#92400E', bg: '#FEF3C7' }; // warning
  return { fg: '#1D4ED8', bg: '#DBEAFE' }; // info
}
