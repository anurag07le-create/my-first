import { jsPDF } from 'jspdf';
import autoTable from 'jspdf-autotable';
import { dateOnly, lotLabel } from '@/lib/format';
import { Stage } from '@/lib/stages';
import { garmentLabel, type Lot, type LotGroup, type LotLine } from '@/lib/types';
import type { OutsideWork } from '@/lib/db/outsideWork';

/**
 * Client-side PDFs mirroring the Flutter job card / challan / bill
 * (lot_detail_screen.dart). A4, 36pt margins; saved as a browser download.
 */
export interface PdfInput {
  lot: Lot;
  lines: LotLine[];
  groups: LotGroup[];
  masterName: string;
}

const M = 36;
const groupName = (g: LotGroup) => `${g.colour} ${garmentLabel[g.type]}`;
const linesOf = (lines: LotLine[], g: LotGroup) => lines.filter((x) => x.groupId === g.id);

function header(doc: jsPDF, subtitle: string) {
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(26);
  doc.text('My First', M, M + 22);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(14);
  doc.text(subtitle, M, M + 42);
  doc.setDrawColor(150);
  doc.line(M, M + 52, doc.internal.pageSize.getWidth() - M, M + 52);
  return M + 52 + 20;
}

function kv(doc: jsPDF, y: number, rows: [string, string][]) {
  doc.setFontSize(11);
  for (const [k, v] of rows) {
    doc.setFont('helvetica', 'bold');
    doc.text(k, M, y);
    doc.setFont('helvetica', 'normal');
    doc.text(v || '', M + 90, y);
    y += 16;
  }
  return y;
}

function footerLines(doc: jsPDF, lines: string[], gap = 24) {
  const h = doc.internal.pageSize.getHeight();
  let y = h - M - gap * (lines.length - 1);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(11);
  for (const l of lines) {
    doc.text(l, M, y);
    y += gap;
  }
}

function table(doc: jsPDF, startY: number, head: string[], body: string[][], foot?: string[]) {
  autoTable(doc, {
    startY,
    head: [head],
    body,
    foot: foot ? [foot] : undefined,
    theme: 'grid',
    margin: { left: M, right: M },
    styles: { fontSize: 11, cellPadding: { top: 5, bottom: 5, left: 6, right: 6 }, lineColor: [120, 120, 120], lineWidth: 0.5, textColor: 20 },
    headStyles: { fillColor: [224, 224, 224], textColor: 20, fontStyle: 'bold' },
    footStyles: { fillColor: [238, 238, 238], textColor: 20, fontStyle: 'bold' },
    columnStyles: { [head.length - 1]: { halign: 'right' } },
  });
}

export function jobCardPdf({ lot, lines, groups, masterName }: PdfInput) {
  const label = lotLabel(lot.lotNo);
  const doc = new jsPDF({ unit: 'pt', format: 'a4' });
  let y = header(doc, 'Job Card');
  y = kv(doc, y, [
    ['Lot no', label],
    ['Challan', lot.challanNo],
    ['Design', lot.designNo],
    ['Colours', lot.colours.join(', ')],
    ['Cutting master', masterName],
  ]);
  const body = groups.map((g) => {
    const gl = linesOf(lines, g);
    return [groupName(g), gl.map((x) => `${x.size}: ${x.qty}`).join(', '), `${gl.reduce((a, x) => a + x.qty, 0)}`];
  });
  table(doc, y + 8, ['Group', 'Size : pieces', 'Total'], body);
  footerLines(doc, ['Jobber name: ____________________________', 'Signature: ____________________________']);
  doc.save(`jobcard-${label}.pdf`);
}

export function challanPdf({ lot, lines }: PdfInput, outside: OutsideWork[] = []) {
  const label = lotLabel(lot.lotNo);
  const packed = lines.filter((x) => x.stage === Stage.packed).reduce((a, x) => a + x.currentQty, 0);
  const invoice = (lot.invoiceNo ?? '').trim();
  const doc = new jsPDF({ unit: 'pt', format: 'a4' });
  let y = header(doc, 'Delivery Challan');
  y = kv(doc, y, [
    ['Lot no', label],
    ['Design', lot.designNo],
    ['Colours', lot.colours.join(', ')],
    ['Packed pieces', `${packed}`],
    ['Invoice no', invoice || '-'],
    ['Date', dateOnly(lot.invoicedAt ?? new Date())],
  ]);
  if (outside.length > 0) {
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(12);
    doc.text('Outside / handwork', M, y + 10);
    table(
      doc,
      y + 18,
      ['Party', 'Work', 'Given', 'Received'],
      outside.map((w) => [w.party, w.workType, `${w.givenTotal}`, w.isReceived ? `${w.receivedTotal}` : '-']),
    );
  }
  footerLines(doc, ['Received by: ____________________________']);
  doc.save(`challan-${label}.pdf`);
}

export function billPdf({ lot, lines, groups, masterName }: PdfInput) {
  const label = lotLabel(lot.lotNo);
  const invoice = (lot.invoiceNo ?? '').trim();
  let total = 0;
  const body = groups.map((g) => {
    const gl = linesOf(lines, g);
    const pcs = gl.filter((x) => x.stage === Stage.packed).reduce((a, x) => a + x.currentQty, 0);
    total += pcs;
    return [groupName(g), gl.map((x) => x.size).join(', '), `${pcs}`];
  });
  const doc = new jsPDF({ unit: 'pt', format: 'a4' });
  let y = header(doc, 'Bill / Invoice');
  y = kv(doc, y, [
    ['Invoice no', invoice || '-'],
    ['Date', dateOnly(lot.invoicedAt ?? new Date())],
    ['Lot no', label],
    ['Challan', lot.challanNo],
    ['Design', lot.designNo],
    ['Colours', lot.colours.join(', ')],
    ['Master', masterName],
  ]);
  table(doc, y + 8, ['Group', 'Sizes', 'Pieces'], body, ['TOTAL', '', `${total}`]);
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(11);
  doc.text('Thank you', doc.internal.pageSize.getWidth() / 2, doc.internal.pageSize.getHeight() - M, { align: 'center' });
  doc.save(`bill-${label}.pdf`);
}
