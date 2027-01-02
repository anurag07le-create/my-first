import {
  IconHome,
  IconLots,
  IconDownload,
  IconScissors,
  IconHistory,
  IconShirt,
  IconTeam,
  IconSettings,
} from '@/components/icons';
import type { NavGroup, NavItem } from '@/lib/nav';

/** Grouped Shop navigation for the desktop sidebar. */
export const shopGroups: NavGroup[] = [
  { labelKey: '', items: [{ href: '/shop', labelKey: 'Stock', icon: IconHome }] },
  {
    labelKey: 'Raw material',
    items: [
      { href: '/shop/inward', labelKey: 'Stock inward', icon: IconDownload },
      { href: '/shop/challan', labelKey: 'Challans', icon: IconScissors },
      { href: '/shop/dupatta', labelKey: 'Dupatta', icon: IconLots },
      { href: '/shop/history', labelKey: 'Factory lots', icon: IconHistory },
    ],
  },
  {
    labelKey: 'Setup',
    items: [
      { href: '/shop/fabrics', labelKey: 'Fabric types', icon: IconShirt },
      { href: '/shop/cut-patterns', labelKey: 'Cut patterns', icon: IconScissors },
      { href: '/shop/jobbers', labelKey: 'Cutting masters', icon: IconTeam },
      { href: '/shop/settings', labelKey: 'Shop settings', icon: IconSettings },
    ],
  },
];

/** Primary shop destinations for the phone bottom bar. */
export const shopPrimary: NavItem[] = [
  { href: '/shop', labelKey: 'Stock', icon: IconHome },
  { href: '/shop/inward', labelKey: 'Inward', icon: IconDownload },
  { href: '/shop/challan', labelKey: 'Challans', icon: IconScissors },
  { href: '/shop/history', labelKey: 'Factory lots', icon: IconHistory },
];

/** Secondary items shown in the phone "More" sheet. */
export const shopSecondary: NavItem[] = [
  { href: '/shop/dupatta', labelKey: 'Dupatta', icon: IconLots },
  { href: '/shop/fabrics', labelKey: 'Fabric types', icon: IconShirt },
  { href: '/shop/cut-patterns', labelKey: 'Cut patterns', icon: IconScissors },
  { href: '/shop/jobbers', labelKey: 'Cutting masters', icon: IconTeam },
  { href: '/shop/settings', labelKey: 'Shop settings', icon: IconSettings },
];
