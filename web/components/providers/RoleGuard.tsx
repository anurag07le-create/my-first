'use client';

import { useEffect } from 'react';
import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { isAdmin } from '@/lib/types';
import { LoadingView } from '@/components/ui/Spinner';

/** Gates an area by role, mirroring AuthGate. Renders children only when allowed. */
export function RoleGuard({ requireAdmin, children }: { requireAdmin: boolean; children: React.ReactNode }) {
  const { session, profile, loading } = useAuth();
  const router = useRouter();

  useEffect(() => {
    if (loading) return;
    if (!session) return router.replace('/login');
    if (!profile || profile.role == null) return router.replace('/onboarding');
    if (profile.mustResetPin) return router.replace('/set-pin');
    const admin = isAdmin(profile);
    if (requireAdmin && !admin) return router.replace('/worker');
    if (!requireAdmin && admin) return router.replace('/admin');
  }, [loading, session, profile, requireAdmin, router]);

  const ok =
    !loading &&
    session &&
    profile &&
    profile.role != null &&
    !profile.mustResetPin &&
    isAdmin(profile) === requireAdmin;

  if (!ok) {
    return (
      <div className="flex min-h-screen items-center justify-center">
        <LoadingView />
      </div>
    );
  }
  return <>{children}</>;
}
