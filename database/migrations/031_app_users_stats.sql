-- ALIN 031 — app users numbers for the dashboard (read only)
-- Counts phones that have the store app with notifications on: total, Android,
-- iPhone, opened in the last 7 days, new in the last 7 days, and per day.
-- Admin only. Safe to run more than once.

begin;

create or replace function public.alin_admin_app_stats(p_days int default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_days int := least(greatest(coalesce(p_days, 30), 7), 180);
  v_today date := (now() at time zone 'Asia/Baghdad')::date;
  v_result jsonb;
begin
  if not coalesce(public.alin_is_admin(), false) then
    raise exception 'هذه المعلومات للإدارة فقط';
  end if;

  with raw as (
    select to_jsonb(f) as x from private.fcm_push_tokens f where f.status = 'active'
  ), devices as (
    select distinct on (coalesce(nullif(x->>'device_hash', ''), x->>'token'))
      lower(coalesce(nullif(x->>'platform', ''), 'android')) as platform,
      nullif(x->>'last_seen_at', '')::timestamptz as last_seen,
      coalesce(nullif(x->>'created_at', '')::timestamptz, nullif(x->>'last_seen_at', '')::timestamptz) as first_seen
    from raw
    order by coalesce(nullif(x->>'device_hash', ''), x->>'token'),
             nullif(x->>'last_seen_at', '')::timestamptz desc nulls last
  ), local_devices as (
    select platform, last_seen, (first_seen at time zone 'Asia/Baghdad')::date as first_day from devices
  ), days as (
    select generate_series(v_today - (v_days - 1), v_today, interval '1 day')::date as d
  )
  select jsonb_build_object(
    'total', (select count(*) from local_devices),
    'android', (select count(*) from local_devices where platform = 'android'),
    'ios', (select count(*) from local_devices where platform = 'ios'),
    'active_7d', (select count(*) from local_devices where last_seen >= now() - interval '7 days'),
    'new_7d', (select count(*) from local_devices where first_day > v_today - 7),
    'days', coalesce((
      select jsonb_agg(jsonb_build_object(
        'day', d,
        'new', (select count(*) from local_devices where first_day = d),
        'total', (select count(*) from local_devices where first_day <= d)
      ) order by d)
      from days
    ), '[]'::jsonb)
  ) into v_result;
  return v_result;
end
$$;

revoke all on function public.alin_admin_app_stats(int) from public, anon;
grant execute on function public.alin_admin_app_stats(int) to authenticated;

commit;
