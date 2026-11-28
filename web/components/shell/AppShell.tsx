'use client';

import { useState } from 'react';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { cn } from '@/lib/cn';
import { useT } from '@/lib/i18n/context';
import { signOut } from '@/lib/db/auth';
import { usePendingLines, useWorkshop } from '@/lib/hooks/data';
import { adminPrimary, adminSecondary, moreItem, workerNav, type NavItem } from '@/lib/nav';
import { CountBadge } from '@/components/ui/Badge';
import { LanguageSwitcher } from '@/components/LanguageSwitcher';
import { Dialog } from '@/components/ui/Dialog';
import { IconLogout, IconShirt } from '@/components/icons';

function isActive(pathname: string, href: string): boolean {
  if (href === '/admin' || href === '/worker') return pathname === href;
  return pathname === href || pathname.startsWith(href + '/');
}

function ApprovalsBadge() {
  const { data } = usePendingLines();
  return <CountBadge count={data.length} />;
}

function NavLink({
  item,
  active,
  onClick,
  showBadge,
}: {
  item: NavItem;
  active: boolean;
  onClick?: () => void;
  showBadge?: boolean;
}) {
  const t = useT();
  const Icon = item.icon;
  return (
    <Link
      href={item.href}
      onClick={onClick}
      className={cn(
        'flex items-center gap-3 rounded-md px-3 py-2.5 font-head text-[15px] font-semibold transition',
        active ? 'bg-primary/10 text-primary' : 'text-muted hover:bg-surface-2 hover:text-ink',
      )}
    >
      <Icon size={20} />
      <span className="flex-1">{t(item.labelKey)}</span>
      {showBadge && item.badge === 'approvals' && <ApprovalsBadge />}
    </Link>
  );
}

export function AppShell({ variant, children }: { variant: 'admin' | 'worker'; children: React.ReactNode }) {
  const t = useT();
  const pathname = usePathname();
  const router = useRouter();
  const { data: workshop } = useWorkshop();
  const [moreOpen, setMoreOpen] = useState(false);

  const primary = variant === 'admin' ? adminPrimary : workerNav;
  const secondary = variant === 'admin' ? adminSecondary : [];
  const sidebarItems = [...primary, ...secondary];

  const doSignOut = async () => {
    await signOut();
    router.replace('/login');
  };

  const brand = (
    <div className="flex items-center gap-2.5">
      <div className="flex h-9 w-9 items-center justify-center rounded-[10px] bg-brand-gradient">
        <IconShirt size={20} className="text-white" />
      </div>
      <div className="min-w-0">
        <div className="truncate font-head text-[15px] font-extrabold text-ink">
          {workshop?.name || 'My First'}
        </div>
        <div className="text-[11px] font-medium text-muted">
          {variant === 'admin' ? 'Admin' : 'Worker'}
        </div>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen bg-bg lg:flex">
      {/* ---- Desktop sidebar ---- */}
      <aside className="sticky top-0 hidden h-screen w-[260px] shrink-0 flex-col border-r border-line bg-surface lg:flex">
        <div className="border-b border-line px-4 py-4">{brand}</div>
        <nav className="scroll-thin flex-1 space-y-1 overflow-y-auto px-3 py-4">
          {sidebarItems.map((item) => (
            <NavLink key={item.href} item={item} active={isActive(pathname, item.href)} showBadge />
          ))}
        </nav>
        <div className="space-y-3 border-t border-line px-3 py-3">
          <LanguageSwitcher />
          <button
            onClick={doSignOut}
            className="flex w-full items-center gap-3 rounded-md px-3 py-2.5 font-head text-[15px] font-semibold text-muted transition hover:bg-danger/10 hover:text-danger"
          >
            <IconLogout size={20} />
            {t('Sign out')}
          </button>
        </div>
      </aside>

      {/* ---- Mobile top bar ---- */}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 flex items-center justify-between border-b border-line bg-surface/90 px-4 py-3 backdrop-blur lg:hidden">
          {brand}
          <LanguageSwitcher compact />
        </header>

        {/* ---- Page content ---- */}
        <main className="scroll-thin flex-1 px-4 pb-24 pt-4 sm:px-6 lg:px-8 lg:pb-8">
          <div className="mx-auto w-full max-w-6xl">{children}</div>
        </main>
      </div>

      {/* ---- Mobile bottom nav ---- */}
      <nav className="fixed inset-x-0 bottom-0 z-30 flex items-stretch border-t border-line bg-surface/95 backdrop-blur lg:hidden">
        {primary.map((item) => {
          const active = isActive(pathname, item.href);
          const Icon = item.icon;
          return (
            <Link
              key={item.href}
              href={item.href}
              className={cn(
                'relative flex flex-1 flex-col items-center gap-0.5 py-2.5 text-[11px] font-bold transition',
                active ? 'text-primary' : 'text-muted',
              )}
            >
              <Icon size={22} />
              {t(item.labelKey)}
            </Link>
          );
        })}
        {variant === 'admin' && (
          <button
            onClick={() => setMoreOpen(true)}
            className="relative flex flex-1 flex-col items-center gap-0.5 py-2.5 text-[11px] font-bold text-muted"
          >
            <moreItem.icon size={22} />
            {t('More')}
            <span className="absolute right-4 top-1.5">
              <ApprovalsBadge />
            </span>
          </button>
        )}
      </nav>

      {/* ---- "More" sheet (admin phone) ---- */}
      {variant === 'admin' && (
        <Dialog open={moreOpen} onClose={() => setMoreOpen(false)} title={t('More')}>
          <div className="space-y-1">
            {secondary.map((item) => (
              <NavLink
                key={item.href}
                item={item}
                active={isActive(pathname, item.href)}
                onClick={() => setMoreOpen(false)}
                showBadge
              />
            ))}
            <div className="my-2 border-t border-line" />
            <button
              onClick={doSignOut}
              className="flex w-full items-center gap-3 rounded-md px-3 py-2.5 font-head text-[15px] font-semibold text-danger"
            >
              <IconLogout size={20} />
              {t('Sign out')}
            </button>
          </div>
        </Dialog>
      )}
    </div>
  );
}
