'use client';

import { useT } from '@/lib/i18n/context';
import { ChipGroup } from '@/components/ui/Segmented';
import { appRoleLabel, type AppRole } from '@/lib/types';

const GROUPS: { title: string; roles: AppRole[] }[] = [
  { title: 'Managers — assign work, no money', roles: ['cutting', 'stitch_incharge', 'qc', 'trim_incharge', 'pack_incharge'] },
  { title: 'Workers — do the work, get paid', roles: ['stitching', 'trimming', 'packing'] },
  { title: 'Shop — raw material', roles: ['shop', 'shop_manager'] },
  { title: 'Sample & view-only', roles: ['sample_approver', 'viewer'] },
  { title: 'Admin — everything', roles: ['admin'] },
];

/** Role multi-select grouped into Managers / Workers / Admin sections. */
export function RolePicker({
  selected,
  onToggle,
}: {
  selected: AppRole[];
  onToggle: (r: AppRole) => void;
}) {
  const t = useT();
  return (
    <div className="space-y-3.5">
      {GROUPS.map((g) => (
        <div key={g.title}>
          <div className="overline mb-1.5">{t(g.title)}</div>
          <ChipGroup
            selected={selected}
            onToggle={(v) => onToggle(v as AppRole)}
            options={g.roles.map((r) => ({ value: r, label: t(appRoleLabel[r]) }))}
          />
        </div>
      ))}
    </div>
  );
}
