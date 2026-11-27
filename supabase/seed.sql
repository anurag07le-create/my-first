-- Minimal seed: one workshop to anchor foreign keys (rename in-app later).
insert into workshops (name)
select 'My First'
where not exists (select 1 from workshops);
