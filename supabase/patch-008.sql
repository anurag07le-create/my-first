alter table worker_private add column if not exists rates jsonb not null default '{}';
