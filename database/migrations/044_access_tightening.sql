-- 044: closes access nobody uses. Nothing in the store, the dashboard or the
-- old website changes; safe to run more than once.
begin;

-- 1) Strangers (anon) only ever read tables; every write goes through a
--    function. RLS already refused the writes, but TRUNCATE ignores RLS.
revoke insert, update, delete, truncate, references, trigger on all tables in schema public from anon;
revoke truncate, references, trigger on all tables in schema public from authenticated;
alter default privileges in schema public revoke insert, update, delete, truncate, references, trigger on tables from anon;
alter default privileges in schema public revoke truncate, references, trigger on tables from authenticated;

-- 2) Money and order views are for signed-in accounts only.
revoke select on public.order_items, public.financial_entries, public.financial_payouts,
  public.admin_settlements, public.teacher_settlements, public.library_settlements,
  public.delegate_settlements from anon;

-- 3) Dashboard functions need a signed-in account.
do $$
declare f regprocedure;
begin
  for f in
    select p.oid::regprocedure from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.proname in (
      'alin_business_notification_mark_read','alin_business_notification_unread_count',
      'alin_business_notifications_mark_all','alin_business_notifications',
      'alin_courier_profile','alin_library_booklet_print_context','alin_library_set_order_note',
      'alin_printer_finance_summary','alin_register_business_fcm_token')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
end $$;

-- 4) Settings marked secret_ are for the admin; a login without an active
--    account reads nothing here.
drop policy if exists settings_read on public.settings;
create policy settings_read on public.settings for select to authenticated
  using (public.alin_is_admin() or (public.alin_current_role() is not null and key !~~ 'secret\_%'));

-- 5) A withdrawal request always starts as pending with a real amount.
drop policy if exists withdrawals_insert on public.withdrawals;
create policy withdrawals_insert on public.withdrawals for insert to authenticated
  with check (
    account_id = public.alin_current_account_id()
    and role = case when public.alin_current_role() = 'courier' then 'delegate' else public.alin_current_role() end
    and status = 'pending' and amount > 0
  );

commit;

-- 6) Pictures open by their link as before; only accounts may list the folder.
do $$
begin
  drop policy if exists alin_public_media_read on storage.objects;
  create policy alin_public_media_read on storage.objects for select to authenticated
    using (bucket_id = 'alin-files' and public.alin_current_role() is not null);
exception when insufficient_privilege then
  raise notice 'storage policy unchanged';
end $$;

notify pgrst, 'reload schema';

select "الفحص", case when ok then 'نعم' else 'لا' end as "تم" from (values
  (1, 'الغريب ما يكدر يكتب ولا يمسح بأي جدول', not exists (
     select 1 from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r','p','v','m')
       and (has_table_privilege('anon', c.oid, 'insert') or has_table_privilege('anon', c.oid, 'update')
         or has_table_privilege('anon', c.oid, 'delete') or has_table_privilege('anon', c.oid, 'truncate')))),
  (2, 'الغريب ما يشوف جداول الماليه والطلبات', not (
     has_table_privilege('anon','public.financial_entries','select') or has_table_privilege('anon','public.order_items','select')
     or has_table_privilege('anon','public.orders','select') or has_table_privilege('anon','public.ledger','select')
     or has_table_privilege('anon','public.settlements','select') or has_table_privilege('anon','public.financial_payouts','select'))),
  (3, 'دوال لوحة التحكم للحسابات بس', not exists (
     select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
       and (p.proname like 'alin\_business\_notif%' or p.proname in ('alin_courier_profile','alin_printer_finance_summary','alin_library_set_order_note','alin_library_booklet_print_context','alin_register_business_fcm_token'))
       and has_function_privilege('anon', p.oid, 'execute'))),
  (4, 'الإعدادات السرية للمدير بس', exists (select 1 from pg_policies where schemaname='public' and policyname='settings_read' and qual like '%secret%')),
  (5, 'طلب السحب يبدي معلّق بس', exists (select 1 from pg_policies where schemaname='public' and policyname='withdrawals_insert' and with_check like '%pending%')),
  (6, 'قائمة الصور للحسابات بس', not exists (select 1 from pg_policies where schemaname='storage' and policyname='alin_public_media_read' and 'anon' = any(roles))),
  (7, 'المتجر يقرا المنتجات والأقسام عادي', has_table_privilege('anon','public.products','select') and has_table_privilege('anon','public.categories','select') and has_table_privilege('anon','public.alin_public_booklets','select'))
) v(n, "الفحص", ok) order by n;
