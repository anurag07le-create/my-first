import { sb } from '@/lib/supabase/client';

/** Private storage buckets (ported from storage_repo.dart). */
export const BUCKETS = {
  lot: 'lot-photos',
  worker: 'worker-photos',
  slip: 'payment-slips',
} as const;

/** Uploads bytes and returns the stored object path. */
export async function uploadFile(
  bucket: string,
  file: Blob,
  path: string,
  contentType = 'image/jpeg',
): Promise<string> {
  const { error } = await sb.storage
    .from(bucket)
    .upload(path, file, { contentType, upsert: true });
  if (error) throw error;
  return path;
}

/** Signed URL for display (valid 1 year). Buckets are private. */
export async function signedUrl(bucket: string, path: string): Promise<string> {
  const { data, error } = await sb.storage.from(bucket).createSignedUrl(path, 60 * 60 * 24 * 365);
  if (error) throw error;
  return data.signedUrl;
}

/** v4 UUID for client-generated primary keys (workers, patterns). */
export function newUuid(): string {
  if (typeof crypto !== 'undefined' && 'randomUUID' in crypto) return crypto.randomUUID();
  // Fallback
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    const v = c === 'x' ? r : (r & 0x3) | 0x8;
    return v.toString(16);
  });
}
