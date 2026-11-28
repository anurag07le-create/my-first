'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { currentUid, requestRole, signOut } from '@/lib/db/auth';
import { uploadFile, BUCKETS } from '@/lib/db/storage';
import { appRoleLabel, type AppRole } from '@/lib/types';
import { Input } from '@/components/ui/Input';
import { Select } from '@/components/ui/Select';
import { Button } from '@/components/ui/Button';
import { PhotoField } from '@/components/PhotoField';
import { EmptyState } from '@/components/ui/EmptyState';
import { useToast } from '@/components/ui/Toast';
import { IconClock } from '@/components/icons';

const SECTIONS: AppRole[] = ['cutting', 'stitching', 'qc', 'trimming', 'packing'];

/** Shown when a signed-in user has no approved role yet. */
export default function OnboardingPage() {
  const router = useRouter();
  const { reloadProfile } = useAuth();
  const toast = useToast();
  const [name, setName] = useState('');
  const [mobile, setMobile] = useState('');
  const [alt, setAlt] = useState('');
  const [role, setRole] = useState<AppRole>('stitching');
  const [photo, setPhoto] = useState<Blob | null>(null);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [sent, setSent] = useState(false);

  const request = async () => {
    if (!name.trim()) return toast.show('Please enter your name.', { error: true });
    if (mobile.replace(/\D/g, '').length < 7)
      return toast.show('Please enter your mobile number.', { error: true });
    if (!photo) return toast.show('Please add your photo.', { error: true });
    setBusy(true);
    try {
      const id = await currentUid();
      let photoPath: string | undefined;
      if (id) photoPath = await uploadFile(BUCKETS.worker, photo, `profiles/${id}.jpg`);
      await requestRole(role, {
        fullName: name.trim(),
        photoPath,
        mobile: mobile.trim(),
        altMobile: alt.trim(),
      });
      setSent(true);
    } catch (e: any) {
      toast.show(`Could not send the request: ${e?.message ?? e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  const recheck = async () => {
    await reloadProfile();
    router.replace('/');
  };

  return (
    <main className="min-h-screen bg-bg">
      <header className="flex items-center justify-between border-b border-line px-5 py-3">
        <h1 className="font-head text-lg font-bold text-ink">Set up access</h1>
        <Button variant="ghost" size="sm" onClick={() => signOut().then(() => router.replace('/login'))}>
          Sign out
        </Button>
      </header>
      <div className="mx-auto max-w-[520px] px-5 py-6">
        {sent ? (
          <div className="flex flex-col items-center">
            <EmptyState
              icon={<IconClock size={48} />}
              title="Request sent"
              subtitle="The admin will approve your access."
            />
            <Button variant="gradient" onClick={recheck} className="mt-2">
              Check again
            </Button>
          </div>
        ) : (
          <div className="flex flex-col gap-4">
            <div>
              <h2 className="font-head text-2xl font-extrabold text-ink">Set up your access</h2>
              <p className="mt-1 text-sm text-muted">
                Add your details and section. The admin will approve you.
              </p>
            </div>
            <PhotoField
              label="Your photo"
              onPicked={(b, preview) => {
                setPhoto(b);
                setPhotoPreview(preview);
              }}
              previewUrl={photoPreview}
            />
            <Input label="Your name" value={name} onChange={(e) => setName(e.target.value)} />
            <Input
              label="Mobile number"
              inputMode="tel"
              value={mobile}
              onChange={(e) => setMobile(e.target.value.replace(/\D/g, ''))}
            />
            <Input
              label="Alter number"
              hint="Your unique employee ID"
              value={alt}
              onChange={(e) => setAlt(e.target.value.toUpperCase())}
            />
            <Select
              label="Section"
              value={role}
              onChange={(e) => setRole(e.target.value as AppRole)}
              options={SECTIONS.map((r) => ({ value: r, label: appRoleLabel[r] }))}
            />
            <Button variant="gradient" size="lg" fullWidth busy={busy} onClick={request}>
              Request access
            </Button>
          </div>
        )}
      </div>
    </main>
  );
}
