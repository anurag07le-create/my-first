'use client';

import { useEffect } from 'react';
import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { canShop, factoryHome } from '@/lib/types';
import { LoadingView } from '@/components/ui/Spinner';

/** Gates the Shop (raw-material) area: admin or the 'shop' role only. */
export function ShopGuard({ children }: { children: React.ReactNode }) {
  const { session, profile, loading, error, reloadProfile } = useAuth();
  const router = useRouter();

  useEffect(() => {
    if (loading) return;
    if (!session) return router.replace('/login');
    if (!profile && error) return;
    if (!profile || profile.role == null) return router.replace('/onboarding');
    if (profile.mustResetPin) return router.replace('/set-pin');
    if (!canShop(profile)) return router.replace(factoryHome(profile));
  }, [loading, session, profile, error, router]);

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

  const ok = !loading && session && profile && profile.role != null && !profile.mustResetPin && canShop(profile);
  if (!ok) {
    return (
      <div className="flex min-h-screen items-center justify-center">
        <LoadingView />
      </div>
    );
  }
  return <>{children}</>;
}
