'use client';

import { useCallback, useEffect, useRef, useState, type KeyboardEvent as ReactKeyboardEvent } from 'react';
import { useRouter } from 'next/navigation';
import { sb } from '@/lib/supabase/client';
import { cn } from '@/lib/cn';
import { useT } from '@/lib/i18n/context';
import { IconSearch } from '@/components/icons';

const OPEN_EVENT = 'mf-open-search';

/** A header button that opens the global search (fires the shared open event). */
export function SearchTrigger({ compact = false }: { compact?: boolean }) {
  const t = useT();
  const open = () => window.dispatchEvent(new Event(OPEN_EVENT));
  if (compact) {
    return (
      <button onClick={open} aria-label={t('Search')} className="inline-flex h-11 w-11 items-center justify-center rounded-md text-ink-2 lg:h-10 lg:w-10">
        <IconSearch size={20} />
      </button>
    );
  }
  return (
    <button
      onClick={open}
      aria-label={t('Search')}
      className="hidden items-center gap-2 rounded-md border border-line bg-surface-2 px-3 py-2 text-sm text-muted transition hover:border-line-strong hover:text-ink lg:flex"
    >
      <IconSearch size={16} />
      <span>{t('Search')}…</span>
      <kbd className="ml-2 rounded border border-line bg-surface px-1.5 py-0.5 font-mono text-[11px] text-muted">Ctrl K</kbd>
    </button>
  );
}

interface Hit {
  key: string;
  kind: string;
  title: string;
  subtitle: string;
  href: string;
}

/**
 * Global search host — mounted once per shell. Opens on Ctrl/Cmd+K or the shared
 * open event, searches challans, stock inward, factory lots (+ jobbers & fabrics
 * on the shop side) by challan no, bill no, design no, party, colour and name.
 */
export function GlobalSearch({ base }: { base: 'admin' | 'shop' }) {
  const t = useT();
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState('');
  const [hits, setHits] = useState<Hit[]>([]);
  const [busy, setBusy] = useState(false);
  const [active, setActive] = useState(0);
  const inputRef = useRef<HTMLInputElement>(null);
  const seq = useRef(0);

  // Ctrl/Cmd+K and the shared open event.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && (e.key === 'k' || e.key === 'K')) {
        e.preventDefault();
        setOpen((v) => !v);
      } else if (e.key === 'Escape') {
        setOpen(false);
      }
    };
    const onOpen = () => setOpen(true);
    window.addEventListener('keydown', onKey);
    window.addEventListener(OPEN_EVENT, onOpen);
    return () => {
      window.removeEventListener('keydown', onKey);
      window.removeEventListener(OPEN_EVENT, onOpen);
    };
  }, []);

  useEffect(() => {
    if (open) {
      const id = setTimeout(() => inputRef.current?.focus(), 30);
      return () => clearTimeout(id);
    }
    setQ('');
    setHits([]);
    setActive(0);
  }, [open]);

  const run = useCallback(
    async (query: string) => {
      const term = query.trim();
      if (!term) {
        setHits([]);
        setBusy(false);
        return;
      }
      const my = ++seq.current;
      setBusy(true);
      // PostgREST's .or() splits on commas/parentheses — strip them from the term.
      const safe = term.replace(/[,()*%]/g, ' ').trim();
      const like = `%${safe}%`;
      const out: Hit[] = [];
      try {
        const [ch, inw, lots, jb, fb] = await Promise.all([
          sb.from('raw_challan').select('id, challan_no, design_no, job_type').is('deleted_at', null).or(`challan_no.ilike.${like},design_no.ilike.${like}`).limit(6),
          sb.from('raw_inward').select('id, party, party_bill_no, party_challan_no').is('deleted_at', null).or(`party.ilike.${like},party_bill_no.ilike.${like},party_challan_no.ilike.${like}`).limit(6),
          (() => {
            const n = Number(safe);
            let f = `challan_no.ilike.${like},design_no.ilike.${like}`;
            if (Number.isFinite(n) && safe !== '') f += `,lot_no.eq.${Math.trunc(n)}`;
            return sb.from('lots').select('id, lot_no, challan_no, design_no').or(f).limit(6);
          })(),
          base === 'shop' ? sb.from('raw_jobbers').select('id, name').ilike('name', like).limit(5) : Promise.resolve({ data: [] as any[] }),
          base === 'shop' ? sb.from('fabric_types').select('id, name, cat').ilike('name', like).limit(5) : Promise.resolve({ data: [] as any[] }),
        ]);
        for (const c of ch.data ?? []) {
          out.push({
            key: `ch-${c.id}`,
            kind: t('Challan'),
            title: `${t('Challan')} ${c.challan_no ?? '—'}`,
            subtitle: [c.design_no ? `${t('Design')} ${c.design_no}` : '', c.job_type === 'factory' ? t('Factory') : t('Outside')].filter(Boolean).join(' · '),
            href: `/shop/challan/${c.id}`,
          });
        }
        for (const i of inw.data ?? []) {
          out.push({
            key: `inw-${i.id}`,
            kind: t('Inward'),
            title: i.party || t('Stock inward'),
            subtitle: [i.party_bill_no ? `${t('Bill')} ${i.party_bill_no}` : '', i.party_challan_no ? `${t('Challan')} ${i.party_challan_no}` : ''].filter(Boolean).join(' · '),
            href: `/shop/inward`,
          });
        }
        for (const l of lots.data ?? []) {
          out.push({
            key: `lot-${l.id}`,
            kind: t('Factory lot'),
            title: `${t('Lot')} ${l.lot_no} · ${l.challan_no ?? ''}`,
            subtitle: l.design_no ? `${t('Design')} ${l.design_no}` : '',
            href: base === 'admin' ? `/admin/lots/${l.id}` : `/shop/history`,
          });
        }
        for (const j of jb.data ?? []) {
          out.push({ key: `jb-${j.id}`, kind: t('Jobber'), title: j.name, subtitle: t('Cutting master'), href: `/shop/jobbers` });
        }
        for (const f of fb.data ?? []) {
          out.push({ key: `fb-${f.id}`, kind: t('Fabric'), title: f.name, subtitle: f.cat === 'bottom' ? t('Bottom') : t('Top'), href: `/shop/fabrics` });
        }
      } finally {
        if (my === seq.current) {
          setHits(out);
          setActive(0);
          setBusy(false);
        }
      }
    },
    [base, t],
  );

  useEffect(() => {
    if (!open) return;
    const id = setTimeout(() => run(q), 220);
    return () => clearTimeout(id);
  }, [q, open, run]);

  const go = (h: Hit) => {
    setOpen(false);
    router.push(h.href);
  };

  const onInputKey = (e: ReactKeyboardEvent) => {
    if (e.key === 'ArrowDown') {
      e.preventDefault();
      setActive((a) => Math.min(a + 1, hits.length - 1));
    } else if (e.key === 'ArrowUp') {
      e.preventDefault();
      setActive((a) => Math.max(a - 1, 0));
    } else if (e.key === 'Enter' && hits[active]) {
      e.preventDefault();
      go(hits[active]);
    }
  };

  if (!open) return null;

  return (
    <div className="fixed inset-0 z-[60] flex items-start justify-center bg-black/40 px-4 pt-[12vh] backdrop-blur-sm" onClick={() => setOpen(false)}>
      <div className="w-full max-w-xl overflow-hidden rounded-xl border border-line bg-surface shadow-2xl" onClick={(e) => e.stopPropagation()}>
        <div className="flex items-center gap-2 border-b border-line px-3">
          <IconSearch size={18} className="shrink-0 text-muted" />
          <input
            ref={inputRef}
            value={q}
            onChange={(e) => setQ(e.target.value)}
            onKeyDown={onInputKey}
            placeholder={t('Search challan no, bill no, design, party…')}
            className="w-full bg-transparent py-3.5 text-sm text-ink outline-none placeholder:text-muted"
          />
          {busy && <span className="h-4 w-4 shrink-0 animate-spin rounded-full border-2 border-line border-t-primary" />}
        </div>
        <div className="max-h-[52vh] overflow-y-auto py-1.5">
          {hits.length === 0 ? (
            <p className="px-4 py-6 text-center text-sm text-muted">{q.trim() ? t('No matches') : t('Type a challan no, bill no, design number or name…')}</p>
          ) : (
            hits.map((h, i) => (
              <button
                key={h.key}
                onMouseEnter={() => setActive(i)}
                onClick={() => go(h)}
                className={cn('flex w-full items-center gap-3 px-4 py-2.5 text-left', i === active ? 'bg-primary-soft' : 'hover:bg-surface-2')}
              >
                <span className="min-w-0 flex-1">
                  <span className="block truncate text-sm font-semibold text-ink">{h.title}</span>
                  {h.subtitle && <span className="block truncate text-xs text-muted">{h.subtitle}</span>}
                </span>
                <span className="shrink-0 rounded border border-line px-1.5 py-0.5 text-[10px] font-semibold uppercase tracking-wide text-muted">{h.kind}</span>
              </button>
            ))
          )}
        </div>
      </div>
    </div>
  );
}
