'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { setPin, clearMustReset, signOut } from '@/lib/db/auth';
import { Input } from '@/components/ui/Input';
import { Button } from '@/components/ui/Button';
import { IconLock } from '@/components/icons';

/** Forced screen when a user still has a temporary PIN: they set their own. */
export default function SetPinPage() {
  const router = useRouter();
  const { reloadProfile } = useAuth();
  const [pin, setPinVal] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    if (pin.length < 6) return setError('The PIN must be 6 digits.');
    if (pin !== pin2.trim()) return setError('The two PINs do not match.');
    setBusy(true);
    try {
      await setPin(pin);
      await clearMustReset();
      await reloadProfile();
      router.replace('/');
    } catch {
      setError('Could not set your PIN. Try again.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <main className="min-h-screen bg-bg">
      <header className="flex justify-end p-4">
        <Button variant="ghost" size="sm" onClick={() => signOut().then(() => router.replace('/login'))}>
          Sign out
        </Button>
      </header>
      <div className="flex items-center justify-center px-6 pb-16">
        <form onSubmit={save} className="w-full max-w-[440px]">
          <div className="mb-6 flex flex-col items-center text-center">
            <div className="flex h-[68px] w-[68px] items-center justify-center rounded-[20px] bg-brand-gradient">
              <IconLock size={32} className="text-white" />
            </div>
            <h1 className="mt-4 font-head text-2xl font-extrabold text-ink">Set your PIN</h1>
            <p className="mt-1 text-sm text-muted">
              Choose a 6-digit PIN only you know. You will use it to sign in.
            </p>
          </div>
          <div className="flex flex-col gap-4">
            <Input
              label="New 6-digit PIN"
              type="password"
              inputMode="numeric"
              maxLength={6}
              value={pin}
              onChange={(e) => setPinVal(e.target.value.replace(/\D/g, ''))}
            />
            <Input
              label="Confirm PIN"
              type="password"
              inputMode="numeric"
              maxLength={6}
              value={pin2}
              onChange={(e) => setPin2(e.target.value.replace(/\D/g, ''))}
            />
            {error && <p className="text-sm font-semibold text-danger">{error}</p>}
            <Button type="submit" variant="gradient" size="lg" fullWidth busy={busy}>
              Save PIN
            </Button>
          </div>
        </form>
      </div>
    </main>
  );
}
