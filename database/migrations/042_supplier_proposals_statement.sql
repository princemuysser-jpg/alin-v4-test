-- 042: المورّد يقترح مادة جديدة، وكشف حساب بين تاريخين.
-- 1) المورّد يكتب المادة وسعرها وصورها وتنتظر موافقتك. ما تطلع بالمتجر إلا إنت توافق وتحدد النسبة.
-- 2) كشف حساب للمورّد: رصيد سابق، بيعات، تسويات، والباقي بنهاية الفترة.
-- ما يغيّر أي مادة أو طلب أو حساب موجود. يحتاج 038 و039 و040 قبله. ينعاد تشغيله بأمان.

begin;

create table if not exists public.supplier_product_proposals (
  id text primary key,
  supplier_id text not null references public.accounts(id),
  name text not null,
  type text not null check (type in ('stationery','gift')),
  price numeric not null check (price > 0),
  pack_size integer,
  pack_price numeric,
  stock numeric not null default 0,
  description text,
  images text[] not null default '{}',
  status text not null default 'pending' check (status in ('pending','approved','rejected','cancelled')),
  admin_note text,
  product_id text,
  reviewed_by text,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists supplier_product_proposals_supplier_idx
  on public.supplier_product_proposals(supplier_id, created_at desc);
create index if not exists supplier_product_proposals_pending_idx
  on public.supplier_product_proposals(created_at) where status = 'pending';

-- الجدول مسدود على الكل، والوصول بس عن طريق الدوال الجوه
alter table public.supplier_product_proposals enable row level security;
revoke all on public.supplier_product_proposals from public, anon, authenticated;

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

create or replace function public.alin_supplier_submit_proposal(p_proposal jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $fn$
declare
  v_id text := public.alin_active_supplier_id();
  v_name text := btrim(coalesce(p_proposal->>'name',''));
  v_type text := coalesce(p_proposal->>'type','stationery');
  v_price numeric; v_stock numeric; v_pack_price numeric; v_pack_size integer;
  v_images text[]; v_new text; v_supplier text;
begin
  begin
    v_price := round(nullif(btrim(p_proposal->>'price'),'')::numeric);
    v_stock := floor(coalesce(nullif(btrim(p_proposal->>'stock'),''),'0')::numeric);
    v_pack_size := nullif(btrim(p_proposal->>'pack_size'),'')::integer;
    v_pack_price := round(nullif(btrim(p_proposal->>'pack_price'),'')::numeric);
  exception when others then raise exception 'الأرقام مو مكتوبة صح';
  end;
  if length(v_name) < 2 or length(v_name) > 120 then raise exception 'اكتب اسم المادة'; end if;
  if v_type not in ('stationery','gift') then raise exception 'اختار النوع: قرطاسية لو هدايا'; end if;
  if v_price is null or v_price <= 0 or v_price > 10000000 then raise exception 'اكتب سعر صحيح'; end if;
  if v_stock < 0 or v_stock > 100000 then raise exception 'العدد غير صحيح'; end if;
  if (v_pack_size is null) <> (v_pack_price is null)
     or v_pack_size < 2 or v_pack_size > 1000 or v_pack_price <= 0 or v_pack_price > 100000000 then
    raise exception 'السيت يحتاج عدد القطع (2 أو أكثر) وسعره';
  end if;
  if jsonb_typeof(coalesce(p_proposal->'images','[]'::jsonb)) <> 'array' then raise exception 'الصور مو صحيحة'; end if;
  select coalesce(array_agg(x order by n), '{}') into v_images
  from jsonb_array_elements_text(coalesce(p_proposal->'images','[]'::jsonb)) with ordinality t(x,n);
  if cardinality(v_images) > 5 then raise exception 'أكثر شي 5 صور'; end if;
  if exists (select 1 from unnest(v_images) i
      where not starts_with(i, 'supplier-proposals/' || v_id || '/') or position('..' in i) > 0) then
    raise exception 'الصور مو صحيحة';
  end if;

  select name into v_supplier from public.accounts where id = v_id for update;
  if (select count(*) from public.supplier_product_proposals where supplier_id = v_id and status = 'pending') >= 20 then
    raise exception 'عندك 20 مادة تنتظر الموافقة. انتظر الإدارة تراجعها';
  end if;
  v_new := 'SPP' || replace(gen_random_uuid()::text,'-','');
  insert into public.supplier_product_proposals(id,supplier_id,name,type,price,pack_size,pack_price,stock,description,images)
  values (v_new, v_id, v_name, v_type, v_price, v_pack_size, v_pack_price, v_stock,
          nullif(left(btrim(coalesce(p_proposal->>'description','')),1000),''), v_images);
  perform public.alin_supplier_flow_push('admin', null, null, null, null, 'مورّد يقترح مادة جديدة',
    v_supplier || ': ' || v_name || ' بسعر ' || to_char(v_price,'FM999,999,999') || ' د.ع. راجعها من المنتجات.', 'supplier_proposal');
  return jsonb_build_object('ok', true, 'id', v_new);
end
$fn$;

create or replace function public.alin_supplier_cancel_proposal(p_id text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare v_id text := public.alin_active_supplier_id();
begin
  update public.supplier_product_proposals set status = 'cancelled', reviewed_at = now()
  where id = p_id and supplier_id = v_id and status = 'pending';
  if not found then raise exception 'الإدارة راجعت هذي المادة، ما تنسحب'; end if;
  return jsonb_build_object('ok', true);
end
$fn$;

create or replace function public.alin_supplier_proposals()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare v_id text := public.alin_active_supplier_id();
begin
  return (select coalesce(jsonb_agg(to_jsonb(q) order by (q.status = 'pending') desc, q.created_at desc), '[]'::jsonb) from (
    select id, name, type, price, pack_size, pack_price, stock, description, images, status, admin_note, created_at, reviewed_at
    from public.supplier_product_proposals
    where supplier_id = v_id and status <> 'cancelled'
    order by (status = 'pending') desc, created_at desc limit 60) q);
end
$fn$;

create or replace function public.alin_admin_supplier_proposals()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
begin
  if not public.alin_is_admin() then raise exception 'غير مصرح'; end if;
  return (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at), '[]'::jsonb) from (
    select p.id, p.supplier_id, a.name as supplier_name, a.phone as supplier_phone, p.name, p.type, p.price,
           p.pack_size, p.pack_price, p.stock, p.description, p.images, p.created_at,
           (select x.supplier_share_percent from public.products x
             where x.supplier_type = 'supplier' and x.supplier_account_id = p.supplier_id and x.deleted_at is null
             order by x.created_at desc nulls last limit 1) as last_share_percent
    from public.supplier_product_proposals p join public.accounts a on a.id = p.supplier_id
    where p.status = 'pending' and a.deleted_at is null
    order by p.created_at limit 200) q);
end
$fn$;

-- الموافقة تنحفظ بس إذا المادة انضافت فعلاً بالمتجر ومربوطة بنفس المورّد
create or replace function public.alin_admin_review_supplier_proposal(
  p_id text, p_approve boolean, p_product_id text default null, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare p public.supplier_product_proposals%rowtype; v_note text := nullif(left(btrim(coalesce(p_note,'')),300),'');
begin
  if not public.alin_is_admin() then raise exception 'غير مصرح'; end if;
  if p_approve is null then raise exception 'اختار موافقة لو رفض'; end if;
  select * into p from public.supplier_product_proposals where id = p_id for update;
  if not found then raise exception 'الاقتراح غير موجود'; end if;
  if p.status = (case when p_approve then 'approved' else 'rejected' end) then
    return jsonb_build_object('ok', true, 'status', p.status);
  end if;
  if p.status = 'cancelled' then raise exception 'المورّد سحب هذا الاقتراح'; end if;
  if p.status <> 'pending' then raise exception 'هذا الاقتراح متراجع من قبل'; end if;
  if p_approve then
    if not exists (select 1 from public.products x where x.id = p_product_id and x.deleted_at is null
        and x.supplier_type = 'supplier' and x.supplier_account_id = p.supplier_id) then
      raise exception 'المادة ما مربوطة بنفس المورّد';
    end if;
  elsif v_note is null then
    raise exception 'اكتب سبب الرفض حتى يعرفه المورّد';
  end if;
  update public.supplier_product_proposals set
    status = case when p_approve then 'approved' else 'rejected' end,
    product_id = case when p_approve then p_product_id end, admin_note = v_note,
    reviewed_by = public.alin_current_account_id(), reviewed_at = now()
  where id = p.id;
  perform public.alin_supplier_flow_push('supplier', p.supplier_id, null, null, null,
    case when p_approve then 'انقبلت مادتك' else 'ما انقبلت مادتك' end,
    p.name || case when p_approve then ' صارت بالمتجر' else '. السبب: ' || v_note end, 'supplier_proposal_reviewed');
  return jsonb_build_object('ok', true, 'status', case when p_approve then 'approved' else 'rejected' end);
end
$fn$;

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

do $grants$
declare f text;
begin
  foreach f in array array[
    'public.alin_supplier_submit_proposal(jsonb)', 'public.alin_supplier_cancel_proposal(text)',
    'public.alin_supplier_proposals()', 'public.alin_admin_supplier_proposals()',
    'public.alin_admin_review_supplier_proposal(text,boolean,text,text)', 'public.alin_supplier_statement(date,date,text)'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
  revoke execute on function public.alin_active_supplier_id() from public, anon, authenticated;
end
$grants$;

-- صور الاقتراح: المورّد يرفع بمجلده بس، وما يكدر يغيّر أو يمسح صور غيره
create or replace function public.alin_can_upload_supplier_image(p_path text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $fn$
  select exists (select 1 from public.accounts a
    where a.auth_user_id = auth.uid() and a.role = 'supplier' and a.status = 'active' and a.deleted_at is null
      and starts_with(p_path, 'supplier-proposals/' || a.id || '/')
      and p_path ~ '\.(webp|png|jpg)$')
$fn$;
revoke execute on function public.alin_can_upload_supplier_image(text) from public, anon;
grant execute on function public.alin_can_upload_supplier_image(text) to authenticated, service_role;

do $storage$
begin
  drop policy if exists alin_supplier_proposal_upload on storage.objects;
  create policy alin_supplier_proposal_upload on storage.objects for insert to authenticated
    with check (bucket_id = 'alin-files' and public.alin_can_upload_supplier_image(name));
exception when others then
  raise warning 'supplier image policy skipped: %', sqlerrm;
end
$storage$;

commit;

select
  case when to_regprocedure('public.alin_supplier_submit_proposal(jsonb)') is not null
    and not has_function_privilege('anon','public.alin_supplier_submit_proposal(jsonb)','execute')
    then 'نعم' else 'لا' end as "اقتراح مادة",
  case when exists (select 1 from pg_policies where schemaname = 'storage' and policyname = 'alin_supplier_proposal_upload')
    then 'نعم' else 'لا' end as "صور الاقتراح",
  case when to_regprocedure('public.alin_supplier_statement(date,date,text)') is not null
    and not has_function_privilege('anon','public.alin_supplier_statement(date,date,text)','execute')
    then 'نعم' else 'لا' end as "كشف الحساب";
