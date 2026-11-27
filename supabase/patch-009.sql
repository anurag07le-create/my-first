alter table lot_lines add column if not exists photos jsonb not null default '{}';
