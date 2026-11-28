'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { signIn, selfSignUp } from '@/lib/db/auth';
import { Input } from '@/components/ui/Input';
import { Button } from '@/components/ui/Button';
import { IconArrowRight, IconCheck, IconLock, IconMail, IconPerson, IconShirt } from '@/components/icons';

export default function LoginPage() {
  const router = useRouter();
  const { session, loading } = useAuth();
  const [signup, setSignup] = useState(false);
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [pin, setPin] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // If already signed in, let the gate route by role.
  useEffect(() => {
    if (!loading && session) router.replace('/');
  }, [loading, session, router]);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    const em = email.trim();
    if (signup && !name.trim()) return setError('Enter your name.');
    if (!em.includes('@')) return setError('Enter a valid email.');
    if (pin.length < 6) return setError('The PIN must be 6 digits.');
    if (signup && pin !== pin2.trim()) return setError('The two PINs do not match.');
    setBusy(true);
    try {
      if (signup) await selfSignUp(em, pin, name.trim());
      else await signIn(em, pin);
      router.replace('/');
    } catch (err: any) {
      const msg = `${err?.message ?? ''}`.toLowerCase();
      if (msg.includes('invalid')) setError('Wrong email or PIN.');
      else setError(err?.message || 'Could not continue. Check your connection and try again.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <main className="flex min-h-screen items-center justify-center bg-hero-gradient p-6">
      <div className="w-full max-w-[440px]">
        <div className="mb-6 flex flex-col items-center text-center">
          <div className="flex h-[76px] w-[76px] items-center justify-center rounded-[22px] bg-white shadow-soft-lg">
            <IconShirt size={40} className="text-primary" />
          </div>
          <h1 className="mt-4 font-head text-[34px] font-extrabold text-white">My First</h1>
          <p className="mt-1 text-[15px] text-white/85">Workshop production, tracked.</p>
        </div>

        <form
          onSubmit={submit}
          className="flex flex-col gap-4 rounded-xl bg-surface p-5 shadow-soft-lg"
        >
          <div>
            <h2 className="font-head text-xl font-bold text-ink">
              {signup ? 'Create your account' : 'Welcome back'}
            </h2>
            <p className="mt-0.5 text-sm text-muted">
              {signup ? 'You can start once the admin approves you.' : 'Sign in to continue'}
            </p>
          </div>

          {signup && (
            <Input
              label="Your name"
              value={name}
              onChange={(e) => setName(e.target.value)}
              icon={<IconPerson size={18} />}
              autoComplete="name"
            />
          )}
          <Input
            label="Email"
            type="email"
            inputMode="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            icon={<IconMail size={18} />}
            autoComplete="email"
          />
          <Input
            label="6-digit PIN"
            type="password"
            inputMode="numeric"
            maxLength={6}
            value={pin}
            onChange={(e) => setPin(e.target.value.replace(/\D/g, ''))}
            icon={<IconLock size={18} />}
            autoComplete={signup ? 'new-password' : 'current-password'}
          />
          {signup && (
            <Input
              label="Confirm PIN"
              type="password"
              inputMode="numeric"
              maxLength={6}
              value={pin2}
              onChange={(e) => setPin2(e.target.value.replace(/\D/g, ''))}
              icon={<IconLock size={18} />}
            />
          )}

          {error && <p className="text-sm font-semibold text-danger">{error}</p>}

          <Button
            type="submit"
            variant="gradient"
            size="lg"
            busy={busy}
            fullWidth
            icon={signup ? <IconCheck size={20} /> : <IconArrowRight size={20} />}
          >
            {signup ? 'Create account' : 'Sign in'}
          </Button>
          <button
            type="button"
            disabled={busy}
            onClick={() => {
              setSignup((s) => !s);
              setError(null);
            }}
            className="text-sm font-bold text-primary hover:underline"
          >
            {signup ? 'I already have a login' : 'New here? Create your account'}
          </button>
        </form>
      </div>
    </main>
  );
}
