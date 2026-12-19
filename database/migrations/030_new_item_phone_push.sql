-- ALIN 030 — send "new item" notifications to phones even when the app is closed
-- Needs the edge function "student-new-item-push" to be deployed first
-- (with "Verify JWT" turned off; it checks its own internal secret).
-- After an item notification is saved (029), the database calls that function,
-- which sends it to every student phone and browser that allowed notifications.
-- Also closes the internal push helpers to visitors (only the server may use them).
-- Safe to run more than once.

create extension if not exists pg_net;

begin;

create or replace function public.alin_push_new_item_notification()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_secret text;
begin
  if new.type is distinct from 'new_item'
     or new.account_id is not null
     or new.status is distinct from 'active'
     or new.role not in ('all', 'student') then
    return new;
  end if;
  begin
    v_secret := public.alin_internal_order_push_secret();
    perform net.http_post(
      url := 'https://dgaikazhbtyjmswpyvrl.supabase.co/functions/v1/student-new-item-push',
      body := jsonb_build_object(
        'notification_id', new.id, 'title', new.title, 'message', new.message,
        'link', new.link, 'type', new.type
      ),
      headers := jsonb_build_object('Content-Type', 'application/json', 'x-alin-internal', v_secret),
      timeout_milliseconds := 30000
    );
  exception when others then
    raise warning 'new item phone push skipped: %', sqlerrm;
  end;
  return new;
end
$$;

revoke all on function public.alin_push_new_item_notification() from public;

drop trigger if exists alin_new_item_phone_push on public.notifications;
create trigger alin_new_item_phone_push
  after insert on public.notifications
  for each row execute function public.alin_push_new_item_notification();

-- Internal push helpers: server only.
do $lock$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as fn
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in ('alin_internal_order_push_secret', 'alin_firebase_service_account_json',
                        'alin_fcm_push_targets', 'alin_disable_fcm_token',
                        'alin_business_fcm_push_targets', 'alin_business_web_push_targets')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', r.fn);
  end loop;
end
$lock$;

commit;

-- How many phones and browsers can receive it (read only).
select
  (select count(*) from public.alin_fcm_push_targets(null)) as phones,
  (select count(*) from public.push_subscriptions where status = 'active') as browsers;
