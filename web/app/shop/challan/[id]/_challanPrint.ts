import { dateDMY, numStr } from '@/lib/format';
import { BUCKETS, signedUrl } from '@/lib/db/storage';
import type { RawChallan, RawChallanLine, RawInward, RawJobber, RawLot, ShopSettings } from '@/lib/shopTypes';
import { SIZE_LABELS } from '@/lib/shopTypes';

export interface ChallanPrintInput {
  settings: ShopSettings | null;
  challan: RawChallan;
  jobber: RawJobber | null;
  lines: RawChallanLine[];
  firstInward: RawInward | null;
  fabricName: string;
  lotsById: Record<string, RawLot>;
}

const esc = (s: unknown) =>
  `${s ?? ''}`.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

/** A bordered DETAILS table (TOP or BOTTOM): columns = colours, rows = lump
 *  lengths (ragged/padded), a bold per-colour totals row, and a TOTAL column
 *  whose first cell is the grand total of all lumps. */
function detailsTable(title: string, lines: RawChallanLine[], lotsById: Record<string, RawLot>): string {
  if (lines.length === 0) return '';
  const cols = lines.map((l) => ({
    colour: l.colour,
    rolls: (l.rawLotId ? lotsById[l.rawLotId]?.rolls : null) ?? [],
  }));
  const maxRows = Math.max(1, ...cols.map((c) => c.rolls.length));
  const colTotals = cols.map((c) => c.rolls.reduce((a, b) => a + b, 0));
  const grand = colTotals.reduce((a, b) => a + b, 0);

  const head = `<tr><th class="hd" colspan="${cols.length + 1}">${esc(title)}</th></tr>
    <tr>${cols.map((c) => `<th>${esc(c.colour)}</th>`).join('')}<th>TOTAL</th></tr>`;

  let body = '';
  for (let r = 0; r < maxRows; r++) {
    body += '<tr>';
    for (const c of cols) body += `<td>${c.rolls[r] != null ? numStr(c.rolls[r]) : ''}</td>`;
    body += `<td class="tot">${r === 0 ? `<b>${numStr(grand)}</b>` : ''}</td>`;
    body += '</tr>';
  }
  const totals = `<tr>${colTotals.map((tot) => `<td class="tot"><b>${numStr(tot)}</b></td>`).join('')}<td></td></tr>`;

  return `<table class="grid details">${head}${body}${totals}</table>`;
}

export function buildChallanHtml(inp: ChallanPrintInput, photoUrl?: string | null): string {
  const { settings, challan: c, jobber, lines, firstInward, fabricName } = inp;
  const firm = settings?.firm || 'My First';
  const topLines = lines.filter((l) => l.cat === 'top');
  const botLines = lines.filter((l) => l.cat === 'bottom');
  const topPcs = topLines.reduce((a, l) => a + l.pieces, 0);
  const botPcs = botLines.reduce((a, l) => a + l.pieces, 0);
  // Cutting banner only prints when a cutting type is set (Factory = Shop cutting).
  const banner = c.cuttingType ? c.cuttingType.toUpperCase() : '';
  // Name = the jobber / cutting master; a Factory challan with no master shows FACTORY.
  const name = jobber?.name || (c.jobType === 'factory' ? 'FACTORY' : '');

  const infoLeft = [
    ['NAME', name],
    ['GST NO.', jobber?.gst || ''],
    ['M.NO.', jobber?.mobile || ''],
    ['DELIVERY DATE', dateDMY(c.returnDate)],
  ];
  const infoRight = [
    ['CH NO', c.challanNo],
    ['DATE', dateDMY(c.chDate)],
    ['PARTY NAME', firstInward?.party || ''],
    ['PARTY CH.NO.', firstInward?.partyChallanNo || ''],
    ['PARTY B NO', firstInward?.partyBillNo || ''],
    ['BILL DATE', dateDMY(firstInward?.billDate ?? null)],
    ['FABRIC', fabricName],
    ['D.NO.', c.designNo],
  ];
  const infoRows = (rows: string[][]) =>
    rows.map(([k, v]) => `<tr><td class="k">${esc(k)}</td><td class="v">${esc(v)}</td></tr>`).join('');

  // Cut summary
  const summary = [
    ['TOP CUT', c.topCut != null ? `${numStr(c.topCut)} MTR` : '-'],
    ['BOTTOM CUT', c.bottomCut != null ? `${numStr(c.bottomCut)} MTR` : '-'],
    ['ASTAR', c.astar || '-'],
    ['LENGTH', c.lengthInch != null ? `${numStr(c.lengthInch)} INCH` : '-'],
    ['TOP TOTAL', `${topPcs}`],
    ['BOTTOM TOTAL', `${botPcs}`],
  ];

  // Size table
  const sizeHead = `<tr><th>SIZE</th>${lines
    .map((l) => `<th>${esc(l.colour)}-${l.cat === 'top' ? 'TOP' : 'BOTT'}</th>`)
    .join('')}</tr>`;
  let sizeBody = '';
  for (let i = 0; i < SIZE_LABELS.length; i++) {
    sizeBody += `<tr><td class="k">${SIZE_LABELS[i]}</td>${lines
      .map((l) => `<td>${l.sizes[i] ?? 0}</td>`)
      .join('')}</tr>`;
  }
  const sizeTotal = `<tr><td class="k"><b>TOTAL</b></td>${lines
    .map((l) => `<td class="tot"><b>${l.pieces}</b></td>`)
    .join('')}</tr>`;

  const rules = (settings?.terms || '')
    .split(/\r?\n/)
    .map((s) => s.trim())
    .filter(Boolean);

  return `<!doctype html><html lang="hi"><head><meta charset="utf-8" />
<title>${esc(firm)} — ${esc(c.challanNo)}</title>
<style>
  @page { size: A4; margin: 10mm; }
  * { box-sizing: border-box; }
  body { font-family: 'Noto Sans Devanagari', Arial, sans-serif; color: #000; margin: 0; padding: 18px; font-size: 12px; }
  .firm { text-align: center; font-size: 26px; font-weight: 800; letter-spacing: 0.5px; }
  .addr { text-align: center; font-size: 12px; margin-top: 2px; white-space: pre-line; }
  .gstline { text-align: center; font-size: 12px; margin-top: 2px; font-weight: 600; }
  .banner { border: 1.5px solid #000; text-align: center; font-weight: 800; letter-spacing: 2px; padding: 5px; margin: 8px 0; font-size: 15px; }
  .info { display: flex; gap: 8px; }
  .info > div { flex: 1; border: 1.5px solid #000; }
  table { border-collapse: collapse; width: 100%; }
  .info table td { padding: 3px 6px; font-size: 12px; vertical-align: top; }
  .info td.k { font-weight: 700; width: 42%; border-right: 1px solid #999; border-bottom: 1px solid #ddd; }
  .info td.v { border-bottom: 1px solid #ddd; }
  .details-wrap { display: flex; gap: 8px; margin-top: 8px; align-items: flex-start; }
  .details-wrap > div { flex: 1; }
  table.grid th, table.grid td { border: 1px solid #000; padding: 3px 5px; text-align: center; font-size: 11px; }
  table.grid th.hd { background: #d9d9d9; font-weight: 800; letter-spacing: 1px; }
  table.grid th { background: #eee; font-weight: 700; }
  /* Total numbers a bit larger than the 11px body so they stand out. */
  table.grid td.tot { font-size: 13px; font-weight: 800; }
  .summary { display: flex; margin-top: 8px; }
  .summary div { flex: 1; border: 1.5px solid #000; padding: 5px; text-align: center; }
  .summary .lbl { font-size: 10px; font-weight: 700; color: #333; }
  .summary .val { font-size: 14px; font-weight: 800; margin-top: 2px; }
  .size td.k { font-weight: 700; background: #f3f3f3; text-align: left; }
  .rules { margin-top: 12px; break-inside: avoid; page-break-inside: avoid; }
  .rules h4 { margin: 0 0 4px; font-size: 13px; font-weight: 800; }
  .rules ol { margin: 0; padding-left: 20px; }
  .rules li { font-size: 12px; line-height: 1.6; }
  .photo { margin-top: 12px; break-inside: avoid; page-break-inside: avoid; }
  .photo h4 { margin: 0 0 4px; font-size: 13px; font-weight: 800; }
  .photo img { max-width: 100%; max-height: 360px; object-fit: contain; display: block; border: 1px solid #000; }
  @media print { body { padding: 0; } .noprint { display: none; } }
  .noprint { text-align: center; margin-bottom: 12px; }
  .noprint button { font-size: 14px; padding: 8px 20px; cursor: pointer; }
</style></head><body>
<div class="noprint"><button onclick="window.print()">Print / Save PDF</button></div>
<div class="firm">${esc(firm)}</div>
${settings?.address ? `<div class="addr">${esc(settings.address)}</div>` : ''}
<div class="gstline">GST NO. ${esc(settings?.firmGst || '')} &nbsp;&nbsp;&nbsp; M. ${esc(settings?.firmMobile || '')}</div>

<div class="banner">JOBWORK</div>

<div class="info">
  <div><table>${infoRows(infoLeft)}</table></div>
  <div><table>${infoRows(infoRight)}</table></div>
</div>

${banner ? `<div class="banner">${esc(banner)}</div>` : ''}

<div class="details-wrap">
  <div>${detailsTable('TOP DETAILS', topLines, inp.lotsById) || '<div style="color:#777;font-size:11px">—</div>'}</div>
  <div>${detailsTable('BOTTOM DETAILS', botLines, inp.lotsById) || '<div style="color:#777;font-size:11px">—</div>'}</div>
</div>

<div class="summary">
  ${summary.map(([k, v]) => `<div><div class="lbl">${esc(k)}</div><div class="val">${esc(v)}</div></div>`).join('')}
</div>

<table class="grid size" style="margin-top:8px">${sizeHead}${sizeBody}${sizeTotal}</table>

${photoUrl ? `<div class="photo"><h4>PHOTO</h4><img src="${esc(photoUrl)}" alt="" /></div>` : ''}

${rules.length ? `<div class="rules"><h4>RULES :</h4><ol>${rules.map((r) => `<li>${esc(r)}</li>`).join('')}</ol></div>` : ''}
</body></html>`;
}

/** Open the challan in a new window ready to print / save as PDF. Resolves a
 *  signed URL for the optional challan photo (private bucket) before writing. */
export async function printChallan(inp: ChallanPrintInput): Promise<void> {
  // Open the window synchronously (inside the click) so it isn't popup-blocked,
  // then fill it once the photo's signed URL (if any) has resolved.
  const w = window.open('', '_blank');
  if (!w) return;
  let photoUrl: string | null = null;
  if (inp.challan.photoUrl) {
    try {
      photoUrl = await signedUrl(BUCKETS.lot, inp.challan.photoUrl);
    } catch {
      photoUrl = null;
    }
  }
  const html = buildChallanHtml(inp, photoUrl);
  w.document.open();
  w.document.write(html);
  w.document.close();
}
