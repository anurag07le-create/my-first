'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { motion } from 'framer-motion';
import { cn } from '@/lib/cn';
import { useT } from '@/lib/i18n/context';
import { useAuth } from '@/components/providers/AuthProvider';
import { signOut } from '@/lib/db/auth';
import { usePendingLines, useWorkshop } from '@/lib/hooks/data';
import { appRoleLabel, isJobberRole, readOnly } from '@/lib/types';
import { adminGroups, adminPrimary, adminSecondary, moreItem, workerNav, type NavItem } from '@/lib/nav';
import { CountBadge } from '@/components/ui/Badge';
import { Avatar } from '@/components/ui/Avatar';
import { BrandMark } from '@/components/BrandMark';
import { LanguageSwitcher } from '@/components/LanguageSwitcher';
import { SwitchSection } from '@/components/shell/SwitchSection';
import { GlobalSearch, SearchTrigger } from '@/components/GlobalSearch';
import { Dialog } from '@/components/ui/Dialog';
import { DropdownMenu } from '@/components/ui/Menu';
import { Tooltip } from '@/components/ui/Tooltip';
import {
  IconLogout,
  IconSettings,
  IconApprovals,
  IconCollapse,
  IconExpand,
  IconChevronDown,
} from '@/components/icons';

function isActive(pathname: string, href: string): boolean {
  if (href === '/admin' || href === '/worker') return pathname === href;
  return pathname === href || pathname.startsWith(href + '/');
}

export function AppShell({ variant, children }: { variant: 'admin' | 'worker'; children: React.ReactNode }) {
  const t = useT();
  const pathname = usePathname();
  const router = useRouter();
  const { profile } = useAuth();
  const { data: workshop } = useWorkshop();
  const [moreOpen, setMoreOpen] = useState(false);
  const [collapsed, setCollapsed] = useState(false);

  // One shared pending-lines subscription for the whole shell (badge count).
  const pending = usePendingLines();
  const approvalsCount = variant === 'admin' ? pending.data.length : 0;

  useEffect(() => {
    try {
      setCollapsed(localStorage.getItem('mf_rail') === '1');
    } catch {}
  }, []);
  const toggleRail = () => {
    setCollapsed((c) => {
      try {
        localStorage.setItem('mf_rail', !c ? '1' : '0');
      } catch {}
      return !c;
    });
  };

  const doSignOut = async () => {
    await signOut();
    router.replace('/login');
  };

  const roleLabel = profile?.role ? appRoleLabel[profile.role] : variant === 'admin' ? 'Admin' : 'Worker';
  const name = profile?.fullName || (variant === 'admin' ? 'Admin' : 'Worker');

  // Managers see no money: "My pay" only for a person with a worker (jobber) role.
  const hasWorkerPay = (profile?.roles ?? []).some(isJobberRole);
  const wNav = hasWorkerPay ? workerNav : workerNav.filter((i) => i.href !== '/worker/pay');
  // A read-only viewer sees a money-free subset: Lots, Team, History.
  const ro = readOnly(profile);
  const VIEWER_HREFS = ['/admin/lots', '/admin/team', '/admin/history'];
  const keep = (items: NavItem[]) => (ro ? items.filter((i) => VIEWER_HREFS.includes(i.href)) : items);
  const groups = variant === 'admin'
    ? (ro ? adminGroups.map((g) => ({ ...g, items: keep(g.items) })).filter((g) => g.items.length) : adminGroups)
    : [{ labelKey: '', items: wNav }];
  const primary = variant === 'admin' ? keep(adminPrimary) : wNav;

  // --- sidebar nav link ---
  const NavLink = ({ item }: { item: NavItem }) => {
    const active = isActive(pathname, item.href);
    const Icon = item.icon;
    const showBadge = item.badge === 'approvals' && approvalsCount > 0;
    const content = (
      <Link
        href={item.href}
        aria-current={active ? 'page' : undefined}
        aria-label={collapsed ? t(item.labelKey) : undefined}
        className={cn(
          'group relative flex w-full items-center rounded-md py-2 font-head text-sm font-semibold transition-colors',
          collapsed ? 'justify-center px-0' : 'gap-3 px-3',
          active ? 'text-primary' : 'text-ink-2 hover:bg-surface-2 hover:text-ink',
        )}
      >
        {active && (
          <motion.span
            layoutId="side-active"
            transition={{ type: 'spring', stiffness: 460, damping: 40 }}
            className="absolute inset-0 rounded-md bg-primary-soft"
          />
        )}
        {active && (
          <motion.span
            layoutId="side-bar"
            transition={{ type: 'spring', stiffness: 460, damping: 40 }}
            className="absolute left-0 top-1/2 h-5 w-[3px] -translate-y-1/2 rounded-r bg-primary"
          />
        )}
        <Icon size={19} className="relative shrink-0" />
        {!collapsed && <span className="relative flex-1 truncate">{t(item.labelKey)}</span>}
        {!collapsed && showBadge && <CountBadge count={approvalsCount} className="relative" />}
      </Link>
    );
    return collapsed ? (
      <Tooltip label={t(item.labelKey)} side="right" className="flex w-full">
        {content}
      </Tooltip>
    ) : (
      content
    );
  };

  return (
    <div className="min-h-screen bg-bg lg:flex">
      {/* ---------- Desktop sidebar ---------- */}
      <aside
        className={cn(
          'sticky top-0 hidden h-screen shrink-0 flex-col border-r border-line bg-surface transition-[width] duration-200 ease-emphasized lg:flex',
          collapsed ? 'w-[74px]' : 'w-[264px]',
        )}
      >
        <div className={cn('flex h-16 items-center border-b border-line', collapsed ? 'justify-center px-0' : 'gap-2.5 px-4')}>
          <BrandMark size={34} />
          {!collapsed && (
            <div className="min-w-0">
              <div className="truncate font-head text-[15px] font-extrabold leading-tight text-ink">
                {workshop?.name || 'My First'}
              </div>
              <div className="overline">{roleLabel}</div>
            </div>
          )}
        </div>

        <nav aria-label="Main" className="scroll-thin flex-1 overflow-y-auto overflow-x-visible px-3 py-4">
          {groups.map((g, gi) => (
            <div key={gi} className={cn(gi > 0 && 'mt-5')}>
              {!collapsed && g.labelKey && <div className="overline mb-1.5 px-3">{t(g.labelKey)}</div>}
              <div className="space-y-0.5">
                {g.items.map((item) => (
                  <NavLink key={item.href} item={item} />
                ))}
              </div>
            </div>
          ))}
        </nav>

        <div className="border-t border-line p-3">
          <button
            onClick={toggleRail}
            aria-expanded={!collapsed}
            aria-label={collapsed ? t('Expand') : t('Collapse')}
            className={cn(
              'flex min-h-[40px] w-full items-center rounded-md py-2 text-sm font-semibold text-muted transition hover:bg-surface-2 hover:text-ink',
              collapsed ? 'justify-center' : 'gap-3 px-3',
            )}
          >
            {collapsed ? <IconExpand size={19} /> : <IconCollapse size={19} />}
            {!collapsed && <span>{t('Collapse')}</span>}
          </button>
        </div>
      </aside>

      {/* ---------- Content column ---------- */}
      <div className="flex min-w-0 flex-1 flex-col">
        {/* Desktop topbar */}
        <header className="sticky top-0 z-30 hidden h-16 items-center justify-end gap-2 border-b border-line glass px-6 lg:flex">
          {variant === 'admin' && !ro && (
            <Link
              href="/admin/approvals"
              className="relative inline-flex h-10 w-10 items-center justify-center rounded-md text-ink-2 transition hover:bg-surface-2 hover:text-ink"
              aria-label={t('Approvals')}
            >
              <IconApprovals size={20} />
              {approvalsCount > 0 && (
                <span className="absolute right-1 top-1">
                  <CountBadge count={approvalsCount} />
                </span>
              )}
            </Link>
          )}
          {variant === 'admin' && <SearchTrigger />}
          <SwitchSection compact />
          <LanguageSwitcher compact />
          <div className="mx-1 h-6 w-px bg-line" />
          <UserMenu name={name} role={roleLabel} photo={profile?.photoUrl} onSettings={variant === 'admin' && !ro ? () => router.push('/admin/settings') : undefined} onSignOut={doSignOut} />
        </header>

        {/* Mobile top app bar */}
        <header className="sticky top-0 z-30 flex h-14 items-center justify-between border-b border-line glass px-4 lg:hidden">
          <div className="flex items-center gap-2.5">
            <BrandMark size={30} />
            <span className="font-head text-[15px] font-extrabold text-ink">{workshop?.name || 'My First'}</span>
          </div>
          <div className="flex items-center gap-1">
            {variant === 'admin' && !ro && (
              <Link href="/admin/approvals" className="relative inline-flex h-11 w-11 items-center justify-center rounded-md text-ink-2" aria-label={t('Approvals')}>
                <IconApprovals size={20} />
                {approvalsCount > 0 && <span className="absolute right-1 top-1"><CountBadge count={approvalsCount} /></span>}
              </Link>
            )}
            {variant === 'admin' && <SearchTrigger compact />}
            <SwitchSection compact />
            <LanguageSwitcher compact />
          </div>
        </header>

        <main className="scroll-thin flex-1 px-4 pb-24 pt-5 sm:px-6 lg:px-8 lg:pb-10 lg:pt-7">
          <div className="mx-auto w-full max-w-6xl animate-fade-up">{children}</div>
        </main>
      </div>

      {/* ---------- Mobile bottom nav ---------- */}
      <nav className="fixed inset-x-0 bottom-0 z-30 flex items-stretch border-t border-line glass pb-[env(safe-area-inset-bottom)] lg:hidden">
        {primary.map((item) => {
          const active = isActive(pathname, item.href);
          const Icon = item.icon;
          return (
            <Link key={item.href} href={item.href} className="relative flex flex-1 flex-col items-center gap-1 py-2.5 text-[11px] font-bold">
              {active && (
                <motion.span layoutId="tab-active" transition={{ type: 'spring', stiffness: 460, damping: 40 }} className="absolute top-0 h-[3px] w-8 rounded-b bg-primary" />
              )}
              <Icon size={21} className={active ? 'text-primary' : 'text-muted'} />
              <span className={active ? 'text-primary' : 'text-muted'}>{t(item.labelKey)}</span>
            </Link>
          );
        })}
        {variant === 'admin' && (
          <button onClick={() => setMoreOpen(true)} className="relative flex flex-1 flex-col items-center gap-1 py-2.5 text-[11px] font-bold text-muted">
            <span className="relative">
              <moreItem.icon size={21} />
              {approvalsCount > 0 && <span className="absolute -right-2 -top-1"><CountBadge count={approvalsCount} /></span>}
            </span>
            {t('More')}
          </button>
        )}
      </nav>

      {/* ---------- "More" sheet ---------- */}
      {variant === 'admin' && (
        <Dialog open={moreOpen} onClose={() => setMoreOpen(false)} title={t('More')}>
          <div className="grid grid-cols-3 gap-2.5">
            {keep(adminSecondary).map((item) => {
              const Icon = item.icon;
              const show = item.badge === 'approvals' && approvalsCount > 0;
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  onClick={() => setMoreOpen(false)}
                  className="relative flex flex-col items-center gap-2 rounded-lg border border-line bg-surface-2 px-2 py-4 text-center text-[12px] font-semibold text-ink-2 transition hover:border-line-strong hover:text-ink"
                >
                  <Icon size={22} className="text-primary" />
                  {t(item.labelKey)}
                  {show && <span className="absolute right-2 top-2"><CountBadge count={approvalsCount} /></span>}
                </Link>
              );
            })}
          </div>
          <button
            onClick={doSignOut}
            className="mt-3 flex w-full items-center justify-center gap-2 rounded-md border border-line py-3 font-head text-sm font-semibold text-danger"
          >
            <IconLogout size={18} />
            {t('Sign out')}
          </button>
        </Dialog>
      )}

      {variant === 'admin' && <GlobalSearch base="admin" />}
    </div>
  );
}

function UserMenu({
  name,
  role,
  photo,
  onSettings,
  onSignOut,
}: {
  name: string;
  role: string;
  photo?: string | null;
  onSettings?: () => void;
  onSignOut: () => void;
}) {
  const t = useT();
  return (
    <DropdownMenu
      align="end"
      items={[
        ...(onSettings ? [{ label: t('Settings'), icon: <IconSettings size={17} />, onClick: onSettings }] : []),
        { label: t('Sign out'), icon: <IconLogout size={17} />, onClick: onSignOut, danger: true },
      ]}
      trigger={({ toggle }) => (
        <button onClick={toggle} className="flex items-center gap-2 rounded-md py-1 pl-1 pr-2 transition hover:bg-surface-2">
          <Avatar path={photo} name={name} size={32} ring />
          <div className="hidden text-left sm:block">
            <div className="max-w-[140px] truncate text-[13px] font-bold leading-tight text-ink">{name}</div>
            <div className="text-[11px] leading-tight text-muted">{role}</div>
          </div>
          <IconChevronDown size={16} className="text-muted" />
        </button>
      )}
    />
  );
}
