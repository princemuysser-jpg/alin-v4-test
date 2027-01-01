-- 045: the account editor had no "admin" choice and saved the platform's
-- admin as a teacher. Puts the account back and makes the slip impossible.
begin;

-- The account lock only lets the server through; for this transaction only.
select set_config('request.jwt.claim.role', 'service_role', true);

update public.accounts
set role = 'admin', admin_level = 'super_admin', status = 'active', deleted_at = null
where id = 'A26623fce0e0e457e9dbdf0' and auth_user_id is not null;

create or replace function public.alin_keep_admin_role()
returns trigger language plpgsql set search_path = public, pg_temp as $$
begin
  -- The SQL editor stays free to do it on purpose; no app or function may.
  if old.role = 'admin' and new.role is distinct from 'admin' and session_user = 'authenticator' then
    raise exception 'حساب المدير ما يتحول لنوع ثاني';
  end if;
  return new;
end $$;
revoke all on function public.alin_keep_admin_role() from public, anon, authenticated;

drop trigger if exists accounts_keep_admin_role on public.accounts;
create trigger accounts_keep_admin_role before update of role on public.accounts
for each row execute function public.alin_keep_admin_role();

commit;

select "الفحص", case when ok then 'نعم' else 'لا' end as "تم" from (values
  (1, 'حساب المدير رجع مدير', exists (select 1 from public.accounts where id = 'A26623fce0e0e457e9dbdf0' and role = 'admin' and admin_level = 'super_admin' and status = 'active' and deleted_at is null)),
  (2, 'الحساب مربوط ببيانات الدخول', exists (select 1 from public.accounts a join auth.users u on u.id = a.auth_user_id where a.id = 'A26623fce0e0e457e9dbdf0')),
  (3, 'حماية نوع حساب المدير', exists (select 1 from pg_trigger where tgname = 'accounts_keep_admin_role' and tgenabled = 'O'))
) v(n, "الفحص", ok) order by n;
