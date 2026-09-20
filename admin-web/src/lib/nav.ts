import {
  Activity,
  Armchair,
  Bell,
  Bot,
  Boxes,
  Building2,
  CalendarDays,
  ClipboardList,
  CreditCard,
  LayoutDashboard,
  MessageSquare,
  Megaphone,
  Package,
  Percent,
  Receipt,
  Scissors,
  ShoppingCart,
  Settings,
  Shield,
  ShieldCheck,
  TrendingUp,
  Users,
  UserCog,
  Wallet,
} from 'lucide-react';
import type { LucideIcon } from 'lucide-react';
import { MODULE_PERMISSIONS, canAccessModule, type ModuleKey } from './permissions';

export interface NavItem {
  href: string;
  label: string;
  icon: LucideIcon;
  module: ModuleKey;
}

export interface NavSection {
  label: string;
  items: NavItem[];
}

export const NAV_SECTIONS: NavSection[] = [
  {
    label: 'Command',
    items: [
      { href: '/dashboard', label: 'Overview', icon: LayoutDashboard, module: 'overview' },
      { href: '/dashboard/branches', label: 'Branches', icon: Building2, module: 'branches' },
      { href: '/dashboard/users', label: 'Staff Accounts', icon: Users, module: 'users' },
      { href: '/dashboard/roles', label: 'Roles & Access', icon: Shield, module: 'roles' },
    ],
  },
  {
    label: 'Operations',
    items: [
      { href: '/dashboard/live', label: 'Live Shop', icon: Activity, module: 'live' },
      { href: '/dashboard/front-desk', label: 'Front Desk', icon: Receipt, module: 'frontDesk' },
      { href: '/dashboard/pos', label: 'POS', icon: ShoppingCart, module: 'pos' },
      { href: '/dashboard/chairs', label: 'Chairs', icon: Armchair, module: 'chairs' },
      { href: '/dashboard/payments', label: 'Payments', icon: ShieldCheck, module: 'payments' },
      { href: '/dashboard/manage', label: 'Catalog', icon: Scissors, module: 'catalog' },
      { href: '/dashboard/availability', label: 'Availability', icon: CalendarDays, module: 'availability' },
    ],
  },
  {
    label: 'Business',
    items: [
      { href: '/dashboard/crm', label: 'Customers', icon: Users, module: 'crm' },
      { href: '/dashboard/finance', label: 'Finance', icon: Wallet, module: 'finance' },
      { href: '/dashboard/payroll', label: 'Payroll', icon: Receipt, module: 'payroll' },
      { href: '/dashboard/demand', label: 'Demand', icon: TrendingUp, module: 'demand' },
      { href: '/dashboard/ai', label: 'AI Assistant', icon: Bot, module: 'ai' },
      { href: '/dashboard/inventory', label: 'Inventory', icon: Boxes, module: 'inventory' },
      { href: '/dashboard/staff', label: 'Staff Economics', icon: UserCog, module: 'staff' },
      { href: '/dashboard/procurement', label: 'Procurement', icon: Package, module: 'procurement' },
      { href: '/dashboard/settings', label: 'Settings', icon: Settings, module: 'settings' },
      { href: '/dashboard/billing', label: 'Billing', icon: CreditCard, module: 'billing' },
    ],
  },
  {
    label: 'Engagement',
    items: [
      { href: '/dashboard/marketing', label: 'Marketing', icon: Megaphone, module: 'marketing' },
      { href: '/dashboard/promotions', label: 'Promotions', icon: Percent, module: 'pricing' },
      { href: '/dashboard/notifications', label: 'Notifications', icon: Bell, module: 'notifications' },
      { href: '/dashboard/reviews', label: 'Reviews', icon: MessageSquare, module: 'reviews' },
      { href: '/dashboard/audit', label: 'Audit Log', icon: ClipboardList, module: 'audit' },
    ],
  },
];

export function filterNavSections(permissions: Set<string> | string[]): NavSection[] {
  return NAV_SECTIONS.map((section) => ({
    ...section,
    items: section.items.filter((item) => canAccessModule(permissions, item.module)),
  })).filter((section) => section.items.length > 0);
}

export function hasPermission(permissions: Set<string> | string[] | undefined, code: string): boolean {
  if (!permissions) return false;
  return new Set(permissions).has(code);
}

export { MODULE_PERMISSIONS };
