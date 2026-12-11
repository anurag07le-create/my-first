'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { motion } from 'framer-motion';
import { useAuth } from '@/components/providers/AuthProvider';
import { signIn, selfSignUp } from '@/lib/db/auth';
import { Input } from '@/components/ui/Input';
import { Button } from '@/components/ui/Button';
import { PinInput } from '@/components/ui/PinInput';
import { Segmented } from '@/components/ui/Segmented';
import { BrandMark } from '@/components/BrandMark';
import { LanguageSwitcher } from '@/components/LanguageSwitcher';
import { IconArrowRight, IconCheck, IconMail, IconPerson, IconLots, IconWallet, IconDownload } from '@/components/icons';

const FEATURES = [
  { icon: IconLots, title: 'Track every lot, stage to stage', body: 'Cutting → stitching → QC → trimming → packing, live.' },
  { icon: IconWallet, title: 'Pay your team, exactly right', body: 'Per-piece dues, advances and history, all computed.' },
  { icon: IconDownload, title: 'Installs like an app, works offline', body: 'A fast PWA on any phone or laptop.' },
];

export default function LoginPage() {
  const router = useRouter();
  const { session, loading } = useAuth();
  const [mode, setMode] = useState<'in' | 'up'>('in');
  const signup = mode === 'up';
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [pin, setPin] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!loading && session) router.replace('/');
  }, [loading, session, router]);

  const submit = async (e?: React.FormEvent) => {
    e?.preventDefault();
    setError(null);
    const em = email.trim();
    if (signup && !name.trim()) return setError('Enter your name.');
    if (!em.includes('@')) return setError('Enter a valid email.');
    if (pin.length < 6) return setError('The PIN must be 6 digits.');
    if (signup && pin !== pin2) return setError('The two PINs do not match.');
    setBusy(true);
    try {
      if (signup) await selfSignUp(em, pin, name.trim());
      else await signIn(em, pin);
      router.replace('/');
    } catch (err: any) {
      const msg = `${err?.message ?? ''}`.toLowerCase();
      if (msg.includes('invalid')) setError('Wrong email or PIN.');
      else setError(err?.message || 'Could not continue. Check your connection and try again.');
      setBusy(false);
    }
  };

  return (
    <main className="flex min-h-screen bg-bg">
      {/* ---------- Hero (left, desktop) ---------- */}
      <aside className="relative hidden w-[46%] max-w-[620px] overflow-hidden lg:flex lg:flex-col">
        <div className="absolute inset-0" style={{ background: 'linear-gradient(150deg, #1b1740 0%, #2a1e6e 45%, #4b2fb0 100%)' }} />
        <div className="absolute inset-0 bg-grid-dots bg-dots-sm opacity-[0.15]" />
        <div className="absolute -left-24 -top-24 h-96 w-96 rounded-full" style={{ background: 'radial-gradient(circle, rgba(124,108,255,0.5), transparent 70%)' }} />
        <div className="absolute -bottom-24 right-0 h-96 w-96 rounded-full" style={{ background: 'radial-gradient(circle, rgba(16,185,129,0.28), transparent 70%)' }} />

        <div className="relative z-10 flex h-full flex-col justify-between p-12">
          <div className="flex items-center gap-3">
            <BrandMark size={44} ring={false} />
            <span className="font-head text-xl font-extrabold text-white">My First</span>
          </div>

          <motion.div initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.5, ease: [0.22, 1, 0.36, 1] }}>
            <h1 className="max-w-md font-head text-[38px] font-extrabold leading-[1.1] tracking-tight text-white">
              Your workshop, run with precision.
            </h1>
            <p className="mt-3 max-w-sm text-[15px] leading-relaxed text-white/70">
              Production, people and payments for your stitching unit — in one calm, fast workspace.
            </p>
            <div className="mt-9 space-y-4">
              {FEATURES.map((f, i) => (
                <motion.div
                  key={i}
                  initial={{ opacity: 0, x: -10 }}
                  animate={{ opacity: 1, x: 0 }}
                  transition={{ delay: 0.15 + i * 0.08, duration: 0.4 }}
                  className="flex items-start gap-3.5"
                >
                  <span className="mt-0.5 inline-flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-white/10 text-white ring-1 ring-inset ring-white/15">
                    <f.icon size={19} />
                  </span>
                  <div>
                    <div className="font-head text-[15px] font-bold text-white">{f.title}</div>
                    <div className="text-[13px] text-white/60">{f.body}</div>
                  </div>
                </motion.div>
              ))}
            </div>
          </motion.div>

          <p className="text-[13px] text-white/40">© {new Date().getFullYear()} My First</p>
        </div>
      </aside>

      {/* ---------- Auth card (right) ---------- */}
      <section className="relative flex flex-1 items-center justify-center p-6">
        <div className="absolute right-5 top-5">
          <LanguageSwitcher compact />
        </div>
        <motion.div
          initial={{ opacity: 0, y: 14 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.4, ease: [0.22, 1, 0.36, 1] }}
          className="w-full max-w-[400px]"
        >
          <div className="mb-7 flex flex-col items-center text-center lg:hidden">
            <BrandMark size={56} />
            <h1 className="mt-3 font-head text-2xl font-extrabold text-ink">My First</h1>
          </div>

          <div className="overline mb-1.5">{signup ? 'Get started' : 'Welcome back'}</div>
          <h2 className="font-head text-[26px] font-extrabold tracking-tight text-ink">
            {signup ? 'Create your account' : 'Sign in'}
          </h2>
          <p className="mt-1 text-sm text-muted">
            {signup ? 'You can start once the admin approves you.' : 'Enter your email and 6-digit PIN.'}
          </p>

          <Segmented
            className="mt-6 w-full [&>button]:flex-1"
            value={mode}
            onChange={(v) => {
              setMode(v as 'in' | 'up');
              setError(null);
            }}
            options={[
              { value: 'in', label: 'Sign in' },
              { value: 'up', label: 'Create account' },
            ]}
          />

          <form onSubmit={submit} className="mt-5 space-y-4">
            {signup && (
              <Input label="Your name" value={name} onChange={(e) => setName(e.target.value)} icon={<IconPerson size={17} />} autoComplete="name" />
            )}
            <Input
              label="Email"
              type="email"
              inputMode="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              icon={<IconMail size={17} />}
              autoComplete="email"
            />
            <div>
              <label className="mb-1.5 block text-[13px] font-semibold text-ink-2">6-digit PIN</label>
              <PinInput value={pin} onChange={setPin} error={!!error} autoFocus={!signup} />
            </div>
            {signup && (
              <div>
                <label className="mb-1.5 block text-[13px] font-semibold text-ink-2">Confirm PIN</label>
                <PinInput value={pin2} onChange={setPin2} />
              </div>
            )}

            {error && <p className="text-[13px] font-semibold text-danger">{error}</p>}

            <Button
              type="submit"
              variant="gradient"
              size="lg"
              fullWidth
              busy={busy}
              iconRight={signup ? <IconCheck size={19} /> : <IconArrowRight size={19} />}
            >
              {signup ? 'Create account' : 'Sign in'}
            </Button>
          </form>
        </motion.div>
      </section>
    </main>
  );
}
