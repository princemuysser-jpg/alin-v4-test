-- ALIN 028 — privacy hardening
-- 1) Phone numbers of teachers, libraries and printers are no longer shown to the public.
-- 2) The full coupon list is no longer readable by visitors. The store checks one typed
--    code at a time with alin_public_coupon(); orders and admin pages are not affected.
-- Safe to run more than once. Nothing is deleted.

begin;

-- ---------------------------------------------------------------------------
-- 1) Hide phone numbers in the public accounts view (column kept, always empty)
-- ---------------------------------------------------------------------------
do $phone$
declare
  v_view regclass := to_regclass('public.alin_public_accounts');
  v_def text;
  v_head text;
  v_tail text;
  v_type text;
  v_opts text;
begin
  if v_view is null then
    raise notice 'alin_public_accounts not found; phone step skipped';
    return;
  end if;
  select format_type(a.atttypid, a.atttypmod) into v_type
  from pg_attribute a where a.attrelid = v_view and a.attname = 'phone' and not a.attisdropped;
  if v_type is null then
    raise notice 'phone column not in alin_public_accounts; nothing to hide';
    return;
  end if;

  v_def := regexp_replace(pg_get_viewdef(v_view, true), ';\s*$', '');
  if v_def ~* 'null::[a-z ]+\s+as\s+phone' then
    raise notice 'phone already hidden';
    return;
  end if;

  -- only touch the column list, before the first FROM
  select m[1], m[2] into v_head, v_tail from regexp_match(v_def, '^(.*?)(\sFROM\s.*)$', 'i') m;
  if v_head is null then
    raise notice 'view text not understood; phone step skipped';
    return;
  end if;
  if v_head !~* '([a-z_]+\.)?phone\s*(,|$)' then
    raise notice 'phone not found in the column list; phone step skipped';
    return;
  end if;
  v_head := regexp_replace(v_head, '([a-z_]+\.)?\mphone\M(\s*)(,|$)', 'NULL::' || v_type || ' AS phone\2\3', 'i');

  select coalesce(' with (' || array_to_string(reloptions, ', ') || ')', '')
    into v_opts from pg_class where oid = v_view;
  execute 'create or replace view public.alin_public_accounts' || v_opts || ' as ' || v_head || v_tail;
end
$phone$;

grant select on public.alin_public_accounts to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2) Coupons: check one code instead of listing them all
-- ---------------------------------------------------------------------------
create or replace function public.alin_public_coupon(p_code text)
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select to_jsonb(c)
  from public.coupons c
  where upper(regexp_replace(c.code, '\s', '', 'g')) = upper(regexp_replace(coalesce(p_code, ''), '\s', '', 'g'))
    and length(regexp_replace(coalesce(p_code, ''), '\s', '', 'g')) between 2 and 64
    and c.status = 'active'
    and c.bound_student_id is null
  limit 1
$$;

revoke all on function public.alin_public_coupon(text) from public;
grant execute on function public.alin_public_coupon(text) to anon, authenticated;

do $coupons$
declare
  v_blockers text;
  r record;
begin
  -- Functions that read coupons as the visitor (not as owner) would stop seeing them.
  -- The store bootstrap is fine: it simply returns an empty coupon list.
  select string_agg(p.oid::regprocedure::text, ', ') into v_blockers
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
    and not p.prosecdef
    and p.prosrc ilike '%coupons%'
    and p.proname not in ('alin_public_store_bootstrap', 'alin_public_coupon')
    and has_function_privilege('anon', p.oid, 'execute');
  if v_blockers is not null then
    raise notice 'coupons step skipped, these functions still read coupons as the visitor: %', v_blockers;
    return;
  end if;

  for r in
    select policyname from pg_policies
    where schemaname = 'public' and tablename = 'coupons'
      and cmd = 'SELECT'
      and ('anon' = any(roles) or 'public' = any(roles))
  loop
    execute format('drop policy %I on public.coupons', r.policyname);
  end loop;

  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'coupons' and policyname = 'coupons_admin_read') then
    create policy coupons_admin_read on public.coupons for select to authenticated using (public.alin_is_admin());
  end if;
end
$coupons$;

commit;
