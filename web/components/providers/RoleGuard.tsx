'use client';

import { useEffect } from 'react';
import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { canFactory, isAdmin, readOnly } from '@/lib/types';
import { LoadingView } from '@/components/ui/Spinner';

/** Gates an area by role, mirroring AuthGate. Renders children only when allowed. */
export function RoleGuard({ requireAdmin, children }: { requireAdmin: boolean; children: React.ReactNode }) {
  const { session, profile, loading, error, reloadProfile } = useAuth();
  const router = useRouter();

  useEffect(() => {
    if (loading) return;
    if (!session) return router.replace('/login');
    // Profile query failed: don't mistake it for "no profile" (would route to onboarding).
    if (!profile && error) return;
    if (!profile || profile.role == null) return router.replace('/onboarding');
    if (profile.mustResetPin) return router.replace('/set-pin');
    // Shop-only people never belong on the Factory side.
    if (!canFactory(profile)) return router.replace('/shop');
    const admin = isAdmin(profile);
    const viewer = readOnly(profile);
    // A read-only viewer uses the admin (factory) view in read-only mode.
    if (requireAdmin && !admin && !viewer) return router.replace('/worker');
    if (!requireAdmin && (admin || viewer)) return router.replace('/admin');
  }, [loading, session, profile, error, requireAdmin, router]);

  if (!loading && session && !profile && error) {
    return (
      <div className="flex min-h-screen flex-col items-center justify-center gap-3 p-6 text-center">
        <p className="text-sm text-muted">{error}</p>
        <button
          onClick={() => reloadProfile()}
          className="rounded-md bg-primary px-4 py-2 text-sm font-bold text-white hover:bg-primary-deep"
        >
          Retry
        </button>
      </div>
    );
  }

  const ok =
    !loading &&
    session &&
    profile &&
    profile.role != null &&
    !profile.mustResetPin &&
    canFactory(profile) &&
    // admins (and read-only viewers) belong on the admin pages; everyone else on worker.
    (requireAdmin ? isAdmin(profile) || readOnly(profile) : !isAdmin(profile) && !readOnly(profile));

  if (!ok) {
    return (
      <div className="flex min-h-screen items-center justify-center">
        <LoadingView />
      </div>
    );
  }
  return <>{children}</>;
}
