'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { motion } from 'framer-motion';
import { useAuth } from '@/components/providers/AuthProvider';
import { setPin, clearMustReset, signOut } from '@/lib/db/auth';
import { Button } from '@/components/ui/Button';
import { PinInput } from '@/components/ui/PinInput';
import { BrandMark } from '@/components/BrandMark';
import { IconLock } from '@/components/icons';

export default function SetPinPage() {
  const router = useRouter();
  const { session, loading, reloadProfile } = useAuth();
  const [pin, setPinVal] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!loading && !session) router.replace('/login');
  }, [loading, session, router]);

  const save = async (e?: React.FormEvent) => {
    e?.preventDefault();
    setError(null);
    if (pin.length < 6) return setError('The PIN must be 6 digits.');
    if (pin !== pin2) return setError('The two PINs do not match.');
    setBusy(true);
    try {
      await setPin(pin);
      await clearMustReset();
      await reloadProfile();
      router.replace('/');
    } catch {
      setError('Could not set your PIN. Try again.');
      setBusy(false);
    }
  };

  return (
    <main className="relative min-h-screen bg-bg">
      <div className="absolute inset-0 bg-grid-dots bg-dots-sm opacity-[0.4]" />
      <header className="relative flex items-center justify-between p-5">
        <BrandMark size={34} />
        <Button variant="ghost" size="sm" onClick={() => signOut().then(() => router.replace('/login'))}>
          Sign out
        </Button>
      </header>
      <div className="relative flex items-center justify-center px-6 pb-20 pt-6">
        <motion.form
          onSubmit={save}
          initial={{ opacity: 0, y: 14 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.4, ease: [0.22, 1, 0.36, 1] }}
          className="w-full max-w-[420px] rounded-2xl border border-line bg-surface p-7 shadow-lg"
        >
          <div className="mb-5 flex flex-col items-center text-center">
            <span className="inline-flex h-14 w-14 items-center justify-center rounded-2xl bg-primary-soft text-primary">
              <IconLock size={26} />
            </span>
            <h1 className="mt-4 font-head text-2xl font-extrabold text-ink">Set your PIN</h1>
            <p className="mt-1 text-sm text-muted">Choose a 6-digit PIN only you know. You&apos;ll use it to sign in.</p>
          </div>
          <div className="space-y-4">
            <div>
              <label className="mb-1.5 block text-[13px] font-semibold text-ink-2">New 6-digit PIN</label>
              <PinInput value={pin} onChange={setPinVal} error={!!error} autoFocus />
            </div>
            <div>
              <label className="mb-1.5 block text-[13px] font-semibold text-ink-2">Confirm PIN</label>
              <PinInput value={pin2} onChange={setPin2} />
            </div>
            {error && <p className="text-[13px] font-semibold text-danger">{error}</p>}
            <Button type="submit" variant="gradient" size="lg" fullWidth busy={busy}>
              Save PIN
            </Button>
          </div>
        </motion.form>
      </div>
    </main>
  );
}
