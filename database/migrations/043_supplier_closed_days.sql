-- 043: «المحل مسدود اليوم» للمورّد + كشف الحساب. يوقف اقتراح المواد.
-- 1) المورّد (أو الإدارة) يسد المحل لحد يوم معين. موادّه تختفي من المتجر وترجع وحدها بيوم الفتح.
--    ما تتغير المواد ولا المخزون، والطلب عليها ينرفض برسالة واضحة إذا جانت بالسلة.
-- 2) الإدارة والمندوب يوصلهم خبر، ويطلع يم الطلب «المحل مسدود».
-- 3) كشف حساب المورّد بين تاريخين (نفسه مال ملف 042).
-- 4) إذا مشغّل 042: يلغي اقتراح المواد وصوره.
-- هذا الملف بدل 042، ويشتغل سواء شغّلت 042 لو لا. يحتاج 038 و039 و040. ينعاد تشغيله بأمان.

begin;

-- إيقاف اقتراح المواد
drop function if exists public.alin_supplier_submit_proposal(jsonb);
drop function if exists public.alin_supplier_cancel_proposal(text);
drop function if exists public.alin_supplier_proposals();
drop function if exists public.alin_admin_supplier_proposals();
drop function if exists public.alin_admin_review_supplier_proposal(text,boolean,text,text);
do $stop$
begin
  if exists (select 1 from pg_policies where schemaname='storage' and policyname='alin_supplier_proposal_upload') then
    drop policy alin_supplier_proposal_upload on storage.objects;
  end if;
  drop function if exists public.alin_can_upload_supplier_image(text);
  if to_regclass('public.supplier_product_proposals') is not null then
    -- إذا بيه اقتراحات محفوظة يبقى مسدود وما ينمسح
    if not exists (select 1 from public.supplier_product_proposals) then
      drop table public.supplier_product_proposals;
    end if;
  end if;
end
$stop$;

create or replace function public.alin_active_supplier_id()
returns text
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare v_id text := public.alin_current_account_id();
begin
  if v_id is null or not exists (select 1 from public.accounts
      where id = v_id and role = 'supplier' and status = 'active' and deleted_at is null) then
    raise exception 'هذا الحساب مو حساب مورّد فعال';
  end if;
  return v_id;
end
$fn$;
revoke execute on function public.alin_active_supplier_id() from public, anon, authenticated;

-- كشف الحساب: المورّد يشوف كشفه بس، والإدارة والمحاسب يشوفون أي مورّد
create or replace function public.alin_supplier_statement(p_from date default null, p_to date default null, p_supplier_id text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_id text; v_name text;
  v_from date := coalesce(p_from, date '2000-01-01');
  v_to date := coalesce(p_to, date '2999-12-31');
begin
  if p_supplier_id is not null and p_supplier_id is distinct from public.alin_current_account_id() then
    if not public.alin_is_finance_staff() then raise exception 'غير مصرح'; end if;
    v_id := p_supplier_id;
  else
    v_id := public.alin_active_supplier_id();
  end if;
  if v_from > v_to then raise exception 'تاريخ البداية بعد تاريخ النهاية'; end if;
  select name into v_name from public.accounts where id = v_id and role = 'supplier' and deleted_at is null;
  if not found then raise exception 'حساب المورّد غير موجود'; end if;

  return (
    with sales as (
      select l.id, o.order_number, o.title, o.qty, o.pack_size, l.merchandise_total, l.supplier as amount,
             l.supplier_settlement_status as status,
             coalesce(o.delivered_at, o.completed_at, l.created_at) as created_at,
             (coalesce(o.delivered_at, o.completed_at, l.created_at) at time zone 'Asia/Baghdad')::date as day
      from public.ledger l join public.orders o on o.id = l.order_id
      where l.supplier_type = 'supplier' and l.supplier_id = v_id and l.supplier > 0
        and l.status not in ('cancelled','reversed')
    ), paid as (
      select s.id, s.amount, s.orders_count, s.note, s.created_at,
             (s.created_at at time zone 'Asia/Baghdad')::date as day
      from public.book_supplier_settlements s
      where s.supplier_type = 'supplier' and s.supplier_id = v_id
    ), t as (
      select (select coalesce(sum(amount),0) from sales where day < v_from) - (select coalesce(sum(amount),0) from paid where day < v_from) as opening,
             (select coalesce(sum(amount),0) from sales where day between v_from and v_to) as earned,
             (select coalesce(sum(amount),0) from paid where day between v_from and v_to) as settled,
             (select count(*) from sales where day between v_from and v_to) as sales_count
    )
    select jsonb_build_object('ok', true, 'supplier_id', v_id, 'supplier_name', v_name, 'from', p_from, 'to', p_to,
      'opening', t.opening, 'earned', t.earned, 'settled', t.settled, 'closing', t.opening + t.earned - t.settled,
      'sales_count', t.sales_count, 'truncated', t.sales_count > 2000,
      'rows', (select coalesce(jsonb_agg(to_jsonb(q) - 'day' order by q.created_at), '[]'::jsonb)
               from (select * from sales where day between v_from and v_to order by created_at limit 2000) q),
      'settlements', (select coalesce(jsonb_agg(to_jsonb(q) - 'day' order by q.created_at), '[]'::jsonb)
               from (select * from paid where day between v_from and v_to) q))
    from t);
end
$fn$;

-- المحل مسدود لحد يوم الفتح (بتوقيت بغداد)
create table if not exists public.supplier_closures (
  supplier_id text primary key references public.accounts(id),
  reopen_on date not null,
  note text,
  closed_by text,
  updated_at timestamptz not null default now()
);
alter table public.supplier_closures enable row level security;
revoke all on public.supplier_closures from public, anon, authenticated;

-- يوم الفتح إذا المحل مسدود هسه، وإلا فارغ
create or replace function public.alin_supplier_reopen_on(p_supplier_id text)
returns date
language sql
stable
security definer
set search_path = public, pg_temp
as $fn$
  select c.reopen_on from public.supplier_closures c
  where c.supplier_id = p_supplier_id and c.reopen_on > (now() at time zone 'Asia/Baghdad')::date
$fn$;
revoke execute on function public.alin_supplier_reopen_on(text) from public;
grant execute on function public.alin_supplier_reopen_on(text) to anon, authenticated, service_role;

create or replace function public.alin_supplier_set_closed(
  p_reopen_on date default null, p_note text default null, p_supplier_id text default null)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_id text; v_name text; v_by_admin boolean := false; v_old date; v_courier record;
  v_today date := (now() at time zone 'Asia/Baghdad')::date;
  v_note text := nullif(left(btrim(coalesce(p_note,'')),200),'');
  v_day text;
begin
  if p_supplier_id is not null and p_supplier_id is distinct from public.alin_current_account_id() then
    if not public.alin_is_admin() then raise exception 'غير مصرح'; end if;
    v_id := p_supplier_id; v_by_admin := true;
  else
    v_id := public.alin_active_supplier_id();
  end if;
  select name into v_name from public.accounts where id = v_id and role = 'supplier' and deleted_at is null for update;
  if not found then raise exception 'حساب المورّد غير موجود'; end if;
  v_old := public.alin_supplier_reopen_on(v_id);

  if p_reopen_on is null then
    delete from public.supplier_closures where supplier_id = v_id;
    if v_old is not null then
      perform public.alin_supplier_flow_push(case when v_by_admin then 'supplier' else 'admin' end,
        case when v_by_admin then v_id end, null, null, null, 'المحل رجع مفتوح',
        v_name || ': المواد رجعت للمتجر.', 'supplier_open');
    end if;
    return jsonb_build_object('ok', true, 'reopen_on', null);
  end if;

  if p_reopen_on <= v_today then raise exception 'يوم الفتح لازم يكون من باچر وبعد'; end if;
  if p_reopen_on > v_today + 60 then raise exception 'أكثر شي 60 يوم'; end if;
  insert into public.supplier_closures(supplier_id, reopen_on, note, closed_by, updated_at)
  values (v_id, p_reopen_on, v_note, public.alin_current_account_id(), now())
  on conflict (supplier_id) do update set reopen_on = excluded.reopen_on, note = excluded.note,
    closed_by = excluded.closed_by, updated_at = now();

  if v_old is distinct from p_reopen_on then
    v_day := to_char(p_reopen_on, 'YYYY/MM/DD');
    perform public.alin_supplier_flow_push(case when v_by_admin then 'supplier' else 'admin' end,
      case when v_by_admin then v_id end, null, null, null, 'محل المورّد مسدود',
      v_name || ' يفتح يوم ' || v_day || '. المواد مخفية من المتجر لحد ما يفتح.'
        || coalesce(' ' || v_note, ''), 'supplier_closed');
    for v_courier in
      select distinct coalesce(o.courier_id, o.delegate_id) as id from public.orders o
      where o.book_supplier_type = 'supplier' and o.book_supplier_account_id = v_id
        and o.status in ('assigned','accepted') and coalesce(o.supplier_status,'') <> 'unavailable'
        and coalesce(o.courier_id, o.delegate_id) is not null
    loop
      perform public.alin_supplier_flow_push('courier', v_courier.id, null, null, null, 'لا تروح للمورّد',
        v_name || ' مسدود لحد يوم ' || v_day || '. انتظر خبر من الإدارة.', 'supplier_closed');
    end loop;
  end if;
  return jsonb_build_object('ok', true, 'reopen_on', p_reopen_on);
end
$fn$;

-- المحلات المسدودة: المورّد يشوف محله بس، والإدارة والمحاسب يشوفون الكل
create or replace function public.alin_supplier_closures()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare v_only text;
begin
  if not public.alin_is_finance_staff() then v_only := public.alin_active_supplier_id(); end if;
  return (select coalesce(jsonb_agg(to_jsonb(q) order by q.reopen_on), '[]'::jsonb) from (
    select c.supplier_id, a.name, c.reopen_on, c.note
    from public.supplier_closures c join public.accounts a on a.id = c.supplier_id
    where c.reopen_on > (now() at time zone 'Asia/Baghdad')::date and a.deleted_at is null
      and (v_only is null or c.supplier_id = v_only)) q);
end
$fn$;

-- المتجر: زبون المتجر ما يشوف مواد المحل المسدود. الإدارة تشوفها عادي.
drop policy if exists products_hide_closed_supplier on public.products;
create policy products_hide_closed_supplier on public.products as restrictive for select to anon
  using (supplier_type is distinct from 'supplier' or public.alin_supplier_reopen_on(supplier_account_id) is null);

-- وإذا المادة جانت بالسلة من قبل، ينرفض الطلب برسالة واضحة
create or replace function public.alin_refuse_closed_supplier_order()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare v_day date; v_title text;
begin
  if new.kind in ('book','booklet') then return new; end if;
  select public.alin_supplier_reopen_on(p.supplier_account_id), coalesce(p.name, p.title) into v_day, v_title
  from public.products p where p.id = new.item_id and p.supplier_type = 'supplier';
  if v_day is not null and not public.alin_is_admin() then
    raise exception '«%» ما متوفرة هسه، ترجع يوم %. شيلها من السلة وكمّل طلبك.', v_title, to_char(v_day,'YYYY/MM/DD')
      using errcode = 'P0001';
  end if;
  return new;
end
$fn$;
revoke execute on function public.alin_refuse_closed_supplier_order() from public, anon, authenticated;
drop trigger if exists orders_supplier_closed_check on public.orders;
create trigger orders_supplier_closed_check
  before insert on public.orders
  for each row execute function public.alin_refuse_closed_supplier_order();

-- معلومات المورّد يم الطلب صار بيها يوم الفتح
create or replace function public.alin_supplier_order_info(p_order_ids text[])
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $fn$
  select coalesce(jsonb_agg(jsonb_build_object(
    'order_id', o.id, 'title', o.title, 'supplier_id', a.id, 'name', a.name, 'phone', a.phone,
    'area', a.area, 'landmark', a.landmark, 'supplier_status', o.supplier_status,
    'supplier_status_at', o.supplier_status_at, 'supplier_note', o.supplier_note,
    'reopen_on', public.alin_supplier_reopen_on(a.id))), '[]'::jsonb)
  from public.orders o
  join public.accounts a on a.id = o.book_supplier_account_id
  where o.id = any(p_order_ids[1:1000]) and o.book_supplier_type = 'supplier'
    and (public.alin_is_finance_staff()
      or public.alin_current_account_id() in (o.courier_id, o.delegate_id))
$fn$;

do $grants$
declare f text;
begin
  foreach f in array array[
    'public.alin_supplier_statement(date,date,text)', 'public.alin_supplier_set_closed(date,text,text)',
    'public.alin_supplier_closures()', 'public.alin_supplier_order_info(text[])'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
end
$grants$;

commit;

select
  case when to_regprocedure('public.alin_supplier_set_closed(date,text,text)') is not null
    and exists (select 1 from pg_policies where tablename='products' and policyname='products_hide_closed_supplier')
    and exists (select 1 from pg_trigger where tgname='orders_supplier_closed_check')
    then 'نعم' else 'لا' end as "المحل مسدود",
  case when to_regprocedure('public.alin_supplier_statement(date,date,text)') is not null
    and not has_function_privilege('anon','public.alin_supplier_statement(date,date,text)','execute')
    then 'نعم' else 'لا' end as "كشف الحساب",
  case when to_regprocedure('public.alin_supplier_submit_proposal(jsonb)') is null
    and not exists (select 1 from pg_policies where policyname='alin_supplier_proposal_upload')
    then 'نعم' else 'لا' end as "اقتراح المواد موقوف";
