'use client';

import { useEffect } from 'react';
import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { isAdmin } from '@/lib/types';
import { LoadingView } from '@/components/ui/Spinner';

/** Decides where to send the user based on auth + role (ports AuthGate). */
export default function Gate() {
  const { session, profile, loading } = useAuth();
  const router = useRouter();

  useEffect(() => {
    if (loading) return;
    if (!session) {
      router.replace('/login');
      return;
    }
    if (!profile) {
      router.replace('/onboarding');
      return;
    }
    if (profile.mustResetPin) {
      router.replace('/set-pin');
      return;
    }
    if (profile.role == null) {
      router.replace('/onboarding');
      return;
    }
    router.replace(isAdmin(profile) ? '/admin' : '/worker');
  }, [loading, session, profile, router]);

  return (
    <div className="flex min-h-screen items-center justify-center">
      <LoadingView />
    </div>
  );
}
