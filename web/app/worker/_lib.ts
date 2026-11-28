import type { AppRole, LotLine } from '@/lib/types';

/** Stage a role acts on (null = none, e.g. cutting). Mirrors workerActionStage. */
export function workerActionStage(r: AppRole | null | undefined): number | null {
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

/** Pieces currently at the line for its stage (mirrors _piecesAt). */
export function piecesAt(x: LotLine): number {
  switch (x.stage) {
    case 1:
      return x.qty;
    case 2:
      return x.q2;
    case 3:
      return x.q2;
    case 4:
      return x.q3;
    default:
      return x.currentQty;
  }
}

/** role -> (ts key written on completion, pieces accessor). Mirrors WorkerPayScreen._spec. */
export function paySpec(
  r: AppRole | null | undefined,
): { key: string; pieces: (x: LotLine) => number } | null {
  switch (r) {
    case 'stitching':
      return { key: '2', pieces: (x) => x.q2 };
    case 'qc':
      return { key: '3', pieces: (x) => x.q2 };
    case 'trimming':
      return { key: '4', pieces: (x) => x.q3 };
    case 'packing':
      return { key: '5', pieces: (x) => x.q4 };
    default:
      return null;
  }
}

/** Per-stage label for the "done, enter pieces" action. */
export function doneLabel(stage: number): string {
  if (stage === 3) return 'Trimming done, enter pieces';
  if (stage === 4) return 'Ironing done, enter pieces';
  return 'Stitching done, enter pieces';
}
