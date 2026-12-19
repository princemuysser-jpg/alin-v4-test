-- ALIN 029 — tell students when a new product or booklet goes live
-- When an item becomes visible in the store (added published, or published later),
-- one notification is added for students: it shows in the store's bell, and
-- open apps show it straight away. Each item notifies once only.
-- Safe to run more than once. Adding a product never fails because of this.

begin;

create or replace function public.alin_store_item_visible(p_kind text, p_row jsonb)
returns boolean
language sql
immutable
as $$
  select case p_kind
    when 'booklet' then coalesce(p_row->>'status','') = 'published'
                    and coalesce(p_row->>'publish_status', p_row->>'status', '') = 'published'
                    and coalesce(p_row->>'deleted_at','') = ''
    else coalesce(p_row->>'status','') = 'published'
         and coalesce(p_row->>'deleted_at','') = ''
  end
$$;

create or replace function public.alin_notify_new_store_item()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_kind text := coalesce(tg_argv[0], 'product');
  v_new jsonb := to_jsonb(new);
  v_old jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) end;
  v_name text;
  v_title text;
  v_message text;
begin
  if not public.alin_store_item_visible(v_kind, v_new) then return new; end if;
  if v_old is not null and public.alin_store_item_visible(v_kind, v_old) then return new; end if;

  v_name := left(coalesce(nullif(btrim(v_new->>'title'),''), nullif(btrim(v_new->>'name'),''), 'منتج جديد'), 90);
  if v_kind = 'booklet' then
    v_title := 'ملزمة جديدة 📘';
    v_message := 'نزلت «' || v_name || '» بمنصة آلين. شوفها هسه واطلبها 👀';
  else
    v_title := 'منتج جديد 🛍️';
    v_message := 'تم إضافة «' || v_name || '» بمنصة آلين. شوفه هسه 👀';
  end if;

  begin
    insert into public.notifications (id, title, message, role, account_id, type, link, status, created_by, created_at, expires_at)
    values (
      'NEW-' || v_kind || '-' || (v_new->>'id'),
      v_title, v_message, 'student', null, 'new_item',
      'alin://store?item=' || (v_new->>'id'),
      'active', 'system', now(), now() + interval '14 days'
    )
    on conflict (id) do nothing;
  exception when others then
    raise warning 'new item notification skipped: %', sqlerrm;
  end;
  return new;
end
$$;

revoke all on function public.alin_notify_new_store_item() from public;

drop trigger if exists alin_new_product_notification on public.products;
create trigger alin_new_product_notification
  after insert or update of status on public.products
  for each row execute function public.alin_notify_new_store_item('product');

do $booklets$
begin
  if to_regclass('public.booklets') is null then return; end if;
  execute 'drop trigger if exists alin_new_booklet_notification on public.booklets';
  if exists (select 1 from information_schema.columns
             where table_schema='public' and table_name='booklets' and column_name='publish_status') then
    execute 'create trigger alin_new_booklet_notification after insert or update of status, publish_status on public.booklets
             for each row execute function public.alin_notify_new_store_item(''booklet'')';
  else
    execute 'create trigger alin_new_booklet_notification after insert or update of status on public.booklets
             for each row execute function public.alin_notify_new_store_item(''booklet'')';
  end if;
end
$booklets$;

commit;

-- Shows how notifications reach phones that have the app closed (read only).
select 'trigger on notifications' as kind, t.tgname::text as name
from pg_trigger t
where t.tgrelid = 'public.notifications'::regclass and not t.tgisinternal
union all
select 'push function', p.proname::text
from pg_proc p
where p.pronamespace = 'public'::regnamespace
  and (p.prosrc ilike '%fcm%' or p.prosrc ilike '%http_post%' or p.proname ilike '%push%')
order by 1, 2;
