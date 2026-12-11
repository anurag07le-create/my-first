'use client';

/**
 * Icon set — thin wrappers over lucide-react under the app's stable `IconX`
 * names, so every screen gets a crisp, consistent icon library without changing
 * its imports. Default stroke is tuned slightly thinner for a refined look.
 */
import {
  LayoutDashboard,
  Package,
  Users,
  CreditCard,
  MoreHorizontal,
  Ruler,
  BarChart3,
  FileText,
  Wallet,
  History,
  KeyRound,
  Settings,
  ClipboardCheck,
  LogOut,
  ListChecks,
  User,
  Plus,
  ChevronRight,
  ChevronLeft,
  ChevronDown,
  ArrowRight,
  Camera,
  Check,
  X,
  Lock,
  Mail,
  Globe,
  Shirt,
  Trash2,
  Menu,
  Clock,
  Download,
  Search,
  Bell,
  PanelLeftClose,
  PanelLeftOpen,
  Sparkles,
  TrendingUp,
  TrendingDown,
  Pencil,
  Phone,
  IndianRupee,
  Scissors,
  Eye,
  type LucideProps,
} from 'lucide-react';

const mk =
  (C: React.ComponentType<LucideProps>) =>
  // eslint-disable-next-line react/display-name
  ({ size = 20, strokeWidth = 1.9, ...p }: LucideProps) =>
    <C size={size} strokeWidth={strokeWidth} {...p} />;

// Navigation
export const IconHome = mk(LayoutDashboard);
export const IconLots = mk(Package);
export const IconTeam = mk(Users);
export const IconPay = mk(CreditCard);
export const IconMore = mk(MoreHorizontal);
export const IconPatterns = mk(Ruler);
export const IconAnalytics = mk(BarChart3);
export const IconReports = mk(FileText);
export const IconWallet = mk(Wallet);
export const IconHistory = mk(History);
export const IconBadge = mk(KeyRound);
export const IconSettings = mk(Settings);
export const IconApprovals = mk(ClipboardCheck);
export const IconLogout = mk(LogOut);
export const IconChecklist = mk(ListChecks);
export const IconPerson = mk(User);

// Actions / glyphs
export const IconPlus = mk(Plus);
export const IconChevronRight = mk(ChevronRight);
export const IconChevronLeft = mk(ChevronLeft);
export const IconChevronDown = mk(ChevronDown);
export const IconArrowRight = mk(ArrowRight);
export const IconCamera = mk(Camera);
export const IconCheck = mk(Check);
export const IconClose = mk(X);
export const IconX = mk(X);
export const IconLock = mk(Lock);
export const IconMail = mk(Mail);
export const IconGlobe = mk(Globe);
export const IconShirt = mk(Shirt);
export const IconTrash = mk(Trash2);
export const IconMenu = mk(Menu);
export const IconClock = mk(Clock);
export const IconDownload = mk(Download);

// New (shell + premium components)
export const IconSearch = mk(Search);
export const IconBell = mk(Bell);
export const IconCollapse = mk(PanelLeftClose);
export const IconExpand = mk(PanelLeftOpen);
export const IconSparkles = mk(Sparkles);
export const IconTrendUp = mk(TrendingUp);
export const IconTrendDown = mk(TrendingDown);
export const IconEdit = mk(Pencil);
export const IconPhone = mk(Phone);
export const IconRupee = mk(IndianRupee);
export const IconScissors = mk(Scissors);
export const IconEye = mk(Eye);
