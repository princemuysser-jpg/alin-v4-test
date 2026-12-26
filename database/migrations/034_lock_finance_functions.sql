-- Finance and admin functions must never run for signed-out visitors.
-- Found: alin_finance_party_summary_v2 returned a teacher's earnings and
-- settlements to anyone holding the public store key.
-- Signed-in dashboard users keep access; nothing else changes.

begin;

do $lock$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as fn
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and (p.proname like 'alin\_finance\_%' or p.proname like 'alin\_admin\_%')
  loop
    execute format('revoke execute on function %s from public, anon', r.fn);
    execute format('grant execute on function %s to authenticated, service_role', r.fn);
  end loop;
end
$lock$;

commit;

-- What signed-out visitors can still run (for review; the store needs some of these).
select p.proname as function_name
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname like 'alin\_%'
  and has_function_privilege('anon', p.oid, 'execute')
order by 1;
