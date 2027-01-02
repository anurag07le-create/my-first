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
  IconRupee,
} from '@/components/icons';

export interface NavItem {
  href: string;
  labelKey: string;
  icon: (p: { size?: number; className?: string }) => React.ReactNode;
  badge?: 'approvals';
}

export interface NavGroup {
  labelKey: string;
  items: NavItem[];
}

/** Grouped admin navigation for the desktop sidebar. */
export const adminGroups: NavGroup[] = [
  { labelKey: '', items: [{ href: '/admin', labelKey: 'Home', icon: IconHome }] },
  {
    labelKey: 'Production',
    items: [
      { href: '/admin/lots', labelKey: 'Lots', icon: IconLots },
      { href: '/admin/handwork', labelKey: 'Add-on work', icon: IconLots },
      { href: '/admin/approvals', labelKey: 'Approvals', icon: IconApprovals, badge: 'approvals' },
      { href: '/admin/analytics', labelKey: 'Analytics', icon: IconAnalytics },
    ],
  },
  {
    labelKey: 'People',
    items: [
      { href: '/admin/team', labelKey: 'Team', icon: IconTeam },
      { href: '/admin/logins', labelKey: 'Logins & access', icon: IconBadge },
    ],
  },
  {
    labelKey: 'Money',
    items: [
      { href: '/admin/pay', labelKey: 'Pay', icon: IconPay },
      { href: '/admin/advances', labelKey: 'Advances', icon: IconWallet },
      { href: '/admin/expenses', labelKey: 'Expenses & salaries', icon: IconRupee },
      { href: '/admin/patterns', labelKey: 'Rate patterns', icon: IconPatterns },
      { href: '/admin/reports', labelKey: 'Reports', icon: IconReports },
    ],
  },
  {
    labelKey: 'System',
    items: [
      { href: '/admin/history', labelKey: 'History', icon: IconHistory },
      { href: '/admin/settings', labelKey: 'Settings', icon: IconSettings },
    ],
  },
];

/** Primary admin destinations for the phone bottom bar. */
export const adminPrimary: NavItem[] = [
  { href: '/admin', labelKey: 'Home', icon: IconHome },
  { href: '/admin/lots', labelKey: 'Lots', icon: IconLots },
  { href: '/admin/handwork', labelKey: 'Add-on work', icon: IconLots },
  { href: '/admin/team', labelKey: 'Team', icon: IconTeam },
  { href: '/admin/pay', labelKey: 'Pay', icon: IconPay },
];

/** Secondary items shown in the phone "More" sheet. */
export const adminSecondary: NavItem[] = [
  { href: '/admin/approvals', labelKey: 'Approvals', icon: IconApprovals, badge: 'approvals' },
  { href: '/admin/analytics', labelKey: 'Analytics', icon: IconAnalytics },
  { href: '/admin/patterns', labelKey: 'Rate patterns', icon: IconPatterns },
  { href: '/admin/advances', labelKey: 'Advances', icon: IconWallet },
  { href: '/admin/expenses', labelKey: 'Expenses & salaries', icon: IconRupee },
  { href: '/admin/reports', labelKey: 'Reports', icon: IconReports },
  { href: '/admin/logins', labelKey: 'Logins & access', icon: IconBadge },
  { href: '/admin/history', labelKey: 'History', icon: IconHistory },
  { href: '/admin/settings', labelKey: 'Settings', icon: IconSettings },
];

export const moreItem: NavItem = { href: '#more', labelKey: 'More', icon: IconMore };

export const workerNav: NavItem[] = [
  { href: '/worker', labelKey: 'My work', icon: IconChecklist },
  { href: '/worker/pay', labelKey: 'My pay', icon: IconWallet },
  { href: '/worker/profile', labelKey: 'Profile', icon: IconPerson },
];
