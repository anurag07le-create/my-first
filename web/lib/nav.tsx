import {
  IconHome,
  IconLots,
  IconTeam,
  IconPay,
  IconMore,
  IconPatterns,
  IconAnalytics,
  IconReports,
  IconWallet,
  IconHistory,
  IconBadge,
  IconSettings,
  IconApprovals,
  IconChecklist,
  IconPerson,
} from '@/components/icons';

export interface NavItem {
  href: string;
  labelKey: string;
  icon: (p: { size?: number; className?: string }) => React.ReactNode;
  /** show a pending-approvals badge on this item. */
  badge?: 'approvals';
}

/** Primary admin destinations (bottom nav on phones). */
export const adminPrimary: NavItem[] = [
  { href: '/admin', labelKey: 'Home', icon: IconHome },
  { href: '/admin/lots', labelKey: 'Lots', icon: IconLots },
  { href: '/admin/team', labelKey: 'Team', icon: IconTeam },
  { href: '/admin/pay', labelKey: 'Pay', icon: IconPay },
];

/** Secondary admin destinations (sidebar + "More" sheet). */
export const adminSecondary: NavItem[] = [
  { href: '/admin/approvals', labelKey: 'Approvals', icon: IconApprovals, badge: 'approvals' },
  { href: '/admin/patterns', labelKey: 'Rate patterns', icon: IconPatterns },
  { href: '/admin/analytics', labelKey: 'Analytics', icon: IconAnalytics },
  { href: '/admin/reports', labelKey: 'Reports', icon: IconReports },
  { href: '/admin/advances', labelKey: 'Advances', icon: IconWallet },
  { href: '/admin/history', labelKey: 'History', icon: IconHistory },
  { href: '/admin/logins', labelKey: 'Logins & access', icon: IconBadge },
  { href: '/admin/settings', labelKey: 'Settings', icon: IconSettings },
];

/** The More button for the phone bottom nav. */
export const moreItem: NavItem = { href: '#more', labelKey: 'More', icon: IconMore };

export const workerNav: NavItem[] = [
  { href: '/worker', labelKey: 'My work', icon: IconChecklist },
  { href: '/worker/pay', labelKey: 'My pay', icon: IconWallet },
  { href: '/worker/profile', labelKey: 'Profile', icon: IconPerson },
];
