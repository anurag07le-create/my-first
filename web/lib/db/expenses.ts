import { sb } from '@/lib/supabase/client';
import { currentUid } from '@/lib/db/auth';
import { workshopId } from '@/lib/db/workshop';
import type { ExpenseKind } from '@/lib/shopTypes';

export interface ExpenseDraft {
  kind: ExpenseKind;
  amount: number;
  payee: string;
  workerId: string | null;
  period: string;
  note: string;
  billNo: string;
  spentOn: string; // yyyy-mm-dd
}

export async function addExpense(d: ExpenseDraft): Promise<void> {
  const { error } = await sb.from('expenses').insert({
    workshop_id: await workshopId(),
    kind: d.kind,
    amount: d.amount,
    payee: d.payee.trim(),
    worker_id: d.workerId,
    period: d.period.trim(),
    note: d.note.trim(),
    bill_no: d.billNo.trim(),
    spent_on: d.spentOn,
    created_by: await currentUid(),
  });
  if (error) throw error;
}

export async function deleteExpense(id: string): Promise<void> {
  const { error } = await sb.from('expenses').delete().eq('id', id);
  if (error) throw error;
}
