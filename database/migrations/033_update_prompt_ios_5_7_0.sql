-- ALIN store app: tell installed apps that 5.7.0 is out.
-- Run ONLY after build 46 is live on the App Store.
-- The prompt is optional (users can tap "لاحقًا"); versions older than
-- 5.6.2 stay forced as before.

create or replace function pg_temp.alin_set_setting(p_key text, p_value text)
returns void language sql as $$
  insert into public.settings (key, value) values (p_key, p_value)
  on conflict (key) do update set value = excluded.value, updated_at = now();
$$;

-- ===== Part 2: App Store (after build 46 is live on the App Store) =====
select pg_temp.alin_set_setting('ios_update_enabled', 'true');
select pg_temp.alin_set_setting('ios_latest_version', '5.7.0');
select pg_temp.alin_set_setting('ios_latest_build', '46');
select pg_temp.alin_set_setting('ios_force_update', 'false');
select pg_temp.alin_set_setting('ios_update_message', 'نزل تحديث جديد لمنصة آلين: تحديد موقع أدق، إشعار بالمنتجات الجديدة، ومدة التوصيل على كل منتج.');

select key, value from public.settings where key like 'ios_%' order by key;
