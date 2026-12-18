-- 027: optional delivery time text for products and booklets ("خلال 24 ساعة").
-- Typed by the admin in the dashboard and shown in the store.
-- Safe to run more than once.

alter table public.products add column if not exists delivery_time text;
alter table public.booklets add column if not exists delivery_time text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'products_delivery_time_len') then
    alter table public.products add constraint products_delivery_time_len
      check (delivery_time is null or char_length(delivery_time) <= 60);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'booklets_delivery_time_len') then
    alter table public.booklets add constraint booklets_delivery_time_len
      check (delivery_time is null or char_length(delivery_time) <= 60);
  end if;
end $$;

-- The public booklets view feeds the store. Add the new column at the end of
-- the live view without changing anything else it already has.
do $$
declare
  v_def text;
  v_opts text;
begin
  if to_regclass('public.alin_public_booklets') is null then
    return;
  end if;
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'alin_public_booklets' and column_name = 'delivery_time'
  ) then
    return;
  end if;
  v_def := pg_get_viewdef('public.alin_public_booklets'::regclass, true);
  v_def := regexp_replace(v_def, ';\s*$', '');
  -- first FROM only: add the column to the end of the select list
  v_def := regexp_replace(v_def, '\s+FROM\s', ',' || chr(10) || '    delivery_time' || chr(10) || '   FROM ', 'i');
  select coalesce(' with (' || array_to_string(reloptions, ', ') || ')', '')
    into v_opts from pg_class where oid = 'public.alin_public_booklets'::regclass;
  execute 'create or replace view public.alin_public_booklets' || v_opts || ' as ' || v_def;
end $$;

grant select on public.alin_public_booklets to anon, authenticated;
