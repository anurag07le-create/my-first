'use client';

import { useEffect } from 'react';
import { useRouter } from 'next/navigation';
import { motion } from 'framer-motion';
import { useAuth } from '@/components/providers/AuthProvider';
import { canFactory, canShop, factoryHome } from '@/lib/types';
import { useT } from '@/lib/i18n/context';
import { BrandMark } from '@/components/BrandMark';
import { LanguageSwitcher } from '@/components/LanguageSwitcher';
import { LoadingView } from '@/components/ui/Spinner';
import { IconScissors, IconShirt, IconArrowRight } from '@/components/icons';

/** Factory vs Shop section chooser (shown when a person can access both). */
export default function ChoosePage() {
  const t = useT();
  const router = useRouter();
  const { session, profile, loading } = useAuth();

  const shop = canShop(profile);
  const factory = canFactory(profile);

  useEffect(() => {
    if (loading) return;
    if (!session) return router.replace('/login');
    if (!profile || profile.role == null) return router.replace('/onboarding');
    if (profile.mustResetPin) return router.replace('/set-pin');
    // Only one side available → skip the chooser.
    if (shop && !factory) router.replace('/shop');
    else if (factory && !shop) router.replace(factoryHome(profile));
  }, [loading, session, profile, shop, factory, router]);

  if (loading || !profile || !(shop && factory)) {
    return (
      <div className="flex min-h-screen items-center justify-center">
        <LoadingView />
      </div>
    );
  }

  const cards = [
    {
      key: 'factory',
      href: factoryHome(profile),
      icon: <IconScissors size={30} />,
      title: t('Factory'),
      body: t('Lots, stitching stages, team, pay and reports.'),
    },
    {
      key: 'shop',
      href: '/shop',
      icon: <IconShirt size={30} />,
      title: t('Shop'),
      body: t('Raw material: stock, inward, cutting challans and jobbers.'),
    },
  ];

  return (
    <main className="relative flex min-h-screen flex-col items-center justify-center bg-bg p-6">
      <div className="absolute right-5 top-5">
        <LanguageSwitcher compact />
      </div>
      <motion.div
        initial={{ opacity: 0, y: 14 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ duration: 0.4, ease: [0.22, 1, 0.36, 1] }}
        className="w-full max-w-2xl"
      >
        <div className="mb-8 flex flex-col items-center text-center">
          <BrandMark size={52} />
          <h1 className="mt-3 font-head text-[26px] font-extrabold tracking-tight text-ink sm:text-[30px]">
            {t('Choose a section')}
          </h1>
          <p className="mt-1 text-sm text-muted">
            {t('You can switch sections any time from the top bar.')}
          </p>
        </div>
        <div className="grid gap-4 sm:grid-cols-2">
          {cards.map((c, i) => (
            <motion.button
              key={c.key}
              onClick={() => router.replace(c.href)}
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.08 + i * 0.06, duration: 0.35 }}
              className="group flex flex-col items-start rounded-xl border border-line bg-surface p-6 text-left shadow-sm transition hover:-translate-y-0.5 hover:border-primary hover:shadow-md"
            >
              <span className="inline-flex h-14 w-14 items-center justify-center rounded-xl bg-primary-soft text-primary">
                {c.icon}
              </span>
              <h2 className="mt-4 font-head text-xl font-extrabold text-ink">{c.title}</h2>
              <p className="mt-1.5 flex-1 text-sm text-muted">{c.body}</p>
              <span className="mt-4 inline-flex items-center gap-1.5 font-head text-sm font-bold text-primary">
                {t('Open')} <IconArrowRight size={16} className="transition group-hover:translate-x-0.5" />
              </span>
            </motion.button>
          ))}
        </div>
      </motion.div>
    </main>
  );
}
