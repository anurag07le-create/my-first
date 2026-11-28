'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { motion } from 'framer-motion';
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
import { BrandMark } from '@/components/BrandMark';
import { IconClock, IconPhone } from '@/components/icons';

const SECTIONS: AppRole[] = ['cutting', 'stitching', 'qc', 'trimming', 'packing'];

export default function OnboardingPage() {
  const router = useRouter();
  const { session, profile, loading, reloadProfile } = useAuth();
  const toast = useToast();
  const [name, setName] = useState('');
  const [mobile, setMobile] = useState('');
  const [alt, setAlt] = useState('');
  const [role, setRole] = useState<AppRole>('stitching');
  const [photo, setPhoto] = useState<Blob | null>(null);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [sent, setSent] = useState(false);

  // Guard: no session → login; already approved → home.
  useEffect(() => {
    if (loading) return;
    if (!session) router.replace('/login');
    else if (profile && profile.role != null) router.replace('/');
  }, [loading, session, profile, router]);

  const request = async () => {
    if (!name.trim()) return toast.show('Please enter your name.', { error: true });
    if (mobile.replace(/\D/g, '').length < 7) return toast.show('Please enter your mobile number.', { error: true });
    if (!photo) return toast.show('Please add your photo.', { error: true });
    setBusy(true);
    try {
      const id = await currentUid();
      let photoPath: string | undefined;
      if (id) photoPath = await uploadFile(BUCKETS.worker, photo, `profiles/${id}.jpg`);
      await requestRole(role, { fullName: name.trim(), photoPath, mobile: mobile.trim(), alterNo: alt.trim() });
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
    <main className="relative min-h-screen bg-bg">
      <div className="absolute inset-0 bg-grid-dots bg-dots-sm opacity-[0.4]" />
      <header className="relative flex items-center justify-between border-b border-line px-5 py-3.5">
        <div className="flex items-center gap-2.5">
          <BrandMark size={32} />
          <span className="font-head text-[15px] font-extrabold text-ink">Set up access</span>
        </div>
        <Button variant="ghost" size="sm" onClick={() => signOut().then(() => router.replace('/login'))}>
          Sign out
        </Button>
      </header>

      <div className="relative mx-auto max-w-[520px] px-5 py-8">
        {sent ? (
          <motion.div initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} className="rounded-2xl border border-line bg-surface p-7 shadow-lg">
            <EmptyState icon={<IconClock size={26} />} title="Request sent" subtitle="The admin will approve your access shortly." />
            <Button variant="gradient" fullWidth onClick={recheck}>
              Check again
            </Button>
          </motion.div>
        ) : (
          <motion.div
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.4, ease: [0.22, 1, 0.36, 1] }}
            className="rounded-2xl border border-line bg-surface p-6 shadow-lg sm:p-7"
          >
            <div className="overline mb-1.5">One-time setup</div>
            <h2 className="font-head text-[24px] font-extrabold tracking-tight text-ink">Set up your access</h2>
            <p className="mt-1 text-sm text-muted">Add your details and section. The admin will approve you.</p>
            <div className="mt-6 space-y-4">
              <PhotoField
                label="Your photo"
                onPicked={(b, preview) => {
                  setPhoto(b);
                  setPhotoPreview(preview);
                }}
                previewUrl={photoPreview}
              />
              <Input label="Your name" value={name} onChange={(e) => setName(e.target.value)} />
              <Input label="Mobile number" inputMode="tel" value={mobile} onChange={(e) => setMobile(e.target.value.replace(/\D/g, ''))} icon={<IconPhone size={17} />} />
              <Input label="Alter number" hint="Your unique employee ID" value={alt} onChange={(e) => setAlt(e.target.value.toUpperCase())} />
              <Select label="Section" value={role} onChange={(e) => setRole(e.target.value as AppRole)} options={SECTIONS.map((r) => ({ value: r, label: appRoleLabel[r] }))} />
              <Button variant="gradient" size="lg" fullWidth busy={busy} onClick={request}>
                Request access
              </Button>
            </div>
          </motion.div>
        )}
      </div>
    </main>
  );
}
