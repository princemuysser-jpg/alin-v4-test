-- 038: حساب «مورّد» للقرطاسية والهدايا (البضاعة تبقى عنده، وياخذ نسبة من سعر البيع).
-- • نوع حساب جديد supplier، وكل قطعة قرطاسية أو هدية تكدر تربطها بمورّد ونسبته.
-- • النسبة تنثبت على الطلب وقت الطلب، ومن يتسلّم الطلب حق المورّد ينحسب بالقيد لحاله،
--   والخصم يبقى على حصة المنصة. أجرة المندوب مستقلة مثل قبل.
-- • المورّد يشوف صفحته: الطلبات اللي لازم يجهزها، موادّه ومخزونها، حقه والتسويات.
-- • الإدارة تصفّي حسابه بزر «تسوية» وينحفظ سند.
-- ما يغيّر أي طلب أو قيد موجود. يعدّل دالة الحسابات الحالية بقاعدة البيانات نفسها،
-- ويوقف بدون أي تغيير إذا شكلها مختلف عن المتوقع.

begin;

-- 1) نوع الحساب وقيود الأنواع
alter table public.accounts drop constraint if exists accounts_role_check;
alter table public.accounts add constraint accounts_role_check
  check (role in ('admin','accountant','teacher','library','courier','printer','supplier'));

alter table public.ledger drop constraint if exists ledger_supplier_type_valid;
alter table public.ledger add constraint ledger_supplier_type_valid
  check (supplier_type is null or supplier_type in ('platform','library','printer','supplier'));

alter table public.book_supplier_settlements drop constraint if exists book_supplier_settlements_supplier_type_check;
alter table public.book_supplier_settlements add constraint book_supplier_settlements_supplier_type_check
  check (supplier_type in ('library','printer','supplier'));

alter table public.orders drop constraint if exists orders_book_share_snapshot_valid;
alter table public.orders add constraint orders_book_share_snapshot_valid check (
  (book_platform_share_percent is null and book_supplier_share_percent is null and book_supplier_type is null)
  or (book_platform_share_percent between 0 and 100
      and book_supplier_share_percent between 0 and 100
      and book_platform_share_percent + book_supplier_share_percent = 100
      and book_supplier_type in ('platform','library','printer','supplier'))
);

-- 2) الإدارة تحوّل حساب (ينسوى كمكتبة) إلى مورّد أو ترجعه
create or replace function public.alin_admin_set_account_supplier(p_account_id text, p_supplier boolean default true)
returns jsonb
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $fn$
declare v_role text;
begin
  if not public.alin_is_admin() then raise exception 'غير مصرح'; end if;
  select role into v_role from public.accounts where id = p_account_id and deleted_at is null for update;
  if not found then raise exception 'الحساب غير موجود'; end if;
  if v_role not in ('library','supplier') then raise exception 'يتحول لمورّد بس حساب منشأ كمكتبة'; end if;
  update public.accounts set role = case when p_supplier then 'supplier' else 'library' end, updated_at = now()
  where id = p_account_id;
  return jsonb_build_object('ok', true, 'id', p_account_id, 'role', case when p_supplier then 'supplier' else 'library' end);
end
$fn$;

-- 3) ربط القطعة بالمورّد: تحقق من الحساب والنسبة
create or replace function public.alin_validate_product_supplier_config()
returns trigger
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $fn$
declare a public.accounts%rowtype;
begin
  if lower(coalesce(new.type,'')) = 'book' then return new; end if;
  if coalesce(new.supplier_type,'') <> 'supplier' then
    if coalesce(new.supplier_type,'') = '' or new.supplier_type = 'platform' then
      new.supplier_type := 'platform';
      new.supplier_account_id := null;
      new.supplier_share_percent := 0;
      new.platform_share_percent := 100;
    end if;
    return new;
  end if;
  if nullif(btrim(coalesce(new.supplier_account_id,'')),'') is null then
    raise exception 'اختر حساب المورّد';
  end if;
  select * into a from public.accounts
  where id = new.supplier_account_id and role = 'supplier' and deleted_at is null;
  if not found then raise exception 'حساب المورّد غير موجود'; end if;
  if new.supplier_share_percent is null or new.supplier_share_percent <= 0 or new.supplier_share_percent > 100 then
    raise exception 'نسبة المورّد لازم تكون بين 1 و100';
  end if;
  new.platform_share_percent := 100 - new.supplier_share_percent;
  new.supplier_name := a.name;
  new.supplier_pickup_enabled := false;
  return new;
end
$fn$;

drop trigger if exists products_validate_supplier_config on public.products;
create trigger products_validate_supplier_config
  before insert or update on public.products
  for each row execute function public.alin_validate_product_supplier_config();

-- 4) تثبيت المورّد ونسبته على الطلب وقت الطلب
create or replace function public.alin_snapshot_product_supplier()
returns trigger
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $fn$
declare p public.products%rowtype;
begin
  if new.kind = 'book' or new.book_supplier_type is not null then return new; end if;
  select * into p from public.products where id = new.item_id;
  if not found or lower(coalesce(p.type,'')) = 'book' then return new; end if;
  if coalesce(p.supplier_type,'') <> 'supplier' or p.supplier_account_id is null
     or coalesce(p.supplier_share_percent,0) <= 0 then
    return new;
  end if;
  new.book_supplier_share_percent := p.supplier_share_percent;
  new.book_platform_share_percent := 100 - p.supplier_share_percent;
  new.book_supplier_account_id := p.supplier_account_id;
  new.book_supplier_type := 'supplier';
  new.book_supplier_name_snapshot := coalesce(nullif(btrim(p.supplier_name),''),
    (select name from public.accounts where id = p.supplier_account_id), 'مورّد');
  new.book_share_snapshot_at := now();
  new.pickup_source_type := 'supplier';
  new.pickup_source_account_id := p.supplier_account_id;
  new.pickup_source_label := 'المورّد ' || new.book_supplier_name_snapshot;
  return new;
end
$fn$;

drop trigger if exists orders_snapshot_product_supplier on public.orders;
create trigger orders_snapshot_product_supplier
  before insert on public.orders
  for each row execute function public.alin_snapshot_product_supplier();

-- 5) دالة الحسابات: حق المورّد بقيد الطلب
do $patch$
declare
  v_def text := pg_get_functiondef('public.alin_upsert_order_finance_atomic(text)'::regprocedure);
  v_new text;
  v_old_else constant text := 'v_library_pct:=public.alin_setting_numeric(''library_profit_percent'',30);';
  v_old_admin constant text := 'v_admin:=greatest(v_total-v_teacher-v_library-v_delegate,0);';
  v_old_lib constant text := 'greatest(v_merchandise-v_teacher,0),';
  v_old_key constant text := 'case when o.kind=''book'' and v_supplier>0 then';
  v_old_profit constant text := 'case when kind=''book'' then v_supplier else book_supplier_profit end';
begin
  if position('v_supplier_type:=''supplier''' in v_def) > 0 then
    raise notice 'دالة الحسابات معدلة من قبل';
    return;
  end if;
  if position(v_old_else in v_def) = 0 or position(v_old_admin in v_def) = 0
     or position(v_old_lib in v_def) = 0 or position(v_old_key in v_def) = 0
     or position(v_old_profit in v_def) = 0 then
    raise exception 'شكل دالة الحسابات مختلف عن المتوقع، ما تغيّر أي شي. أرسل هذي الرسالة حتى أراجعها';
  end if;
  v_new := replace(v_def, v_old_else, v_old_else || '
    if coalesce(o.book_supplier_type,'''')=''supplier'' and o.book_supplier_account_id is not null
       and coalesce(o.book_supplier_share_percent,0)>0 then
      v_supplier_id:=o.book_supplier_account_id;
      v_supplier_type:=''supplier'';
      v_supplier_name:=o.book_supplier_name_snapshot;
      v_supplier:=least(v_merchandise,round((v_merchandise+greatest(coalesce(o.discount,0),0))*o.book_supplier_share_percent/100));
    end if;');
  v_new := replace(v_new, v_old_admin, 'v_admin:=greatest(v_total-v_teacher-v_library-v_delegate-v_supplier,0);');
  v_new := replace(v_new, v_old_lib, 'greatest(v_merchandise-v_teacher-v_supplier,0),');
  v_new := replace(v_new, v_old_key, 'case when (o.kind=''book'' or v_supplier_type=''supplier'') and v_supplier>0 then');
  v_new := replace(v_new, v_old_profit, 'case when kind=''book'' or v_supplier>0 then v_supplier else book_supplier_profit end');
  execute v_new;
end
$patch$;

-- 6) صفحة المورّد
create or replace function public.alin_supplier_summary()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public','pg_temp'
as $fn$
declare v_id text := public.alin_current_account_id(); v_name text;
begin
  select name into v_name from public.accounts
  where id = v_id and role = 'supplier' and status = 'active' and deleted_at is null;
  if not found then raise exception 'هذا الحساب مو حساب مورّد فعال'; end if;
  return jsonb_build_object(
    'ok', true, 'supplier_id', v_id, 'supplier_name', v_name,
    'pending', (select coalesce(sum(l.supplier),0) from public.ledger l
                where l.supplier_type='supplier' and l.supplier_id=v_id and l.supplier_settlement_status='pending'
                  and l.status not in ('cancelled','reversed')),
    'settled', (select coalesce(sum(l.supplier),0) from public.ledger l
                where l.supplier_type='supplier' and l.supplier_id=v_id and l.supplier_settlement_status='settled'
                  and l.status not in ('cancelled','reversed')),
    'sold_count', (select count(*) from public.ledger l
                where l.supplier_type='supplier' and l.supplier_id=v_id and l.supplier>0
                  and l.status not in ('cancelled','reversed')),
    'sales_total', (select coalesce(sum(l.merchandise_total),0) from public.ledger l
                where l.supplier_type='supplier' and l.supplier_id=v_id and l.supplier>0
                  and l.status not in ('cancelled','reversed')),
    'open_orders', (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at), '[]'::jsonb) from (
        select o.id, o.order_number, o.title, o.qty, o.status, o.created_at, o.product_variant_name,
               o.fulfillment_type, o.delivery_area,
               (select a.name from public.accounts a where a.id = coalesce(o.courier_id,o.delegate_id)) as courier_name
        from public.orders o
        where o.book_supplier_type='supplier' and o.book_supplier_account_id=v_id
          and o.status not in ('completed','cancelled','rejected')
        order by o.created_at limit 200) q),
    'rows', (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc), '[]'::jsonb) from (
        select l.id, o.order_number, o.title, o.qty, l.merchandise_total, l.supplier as amount,
               l.supplier_settlement_status as status, coalesce(o.delivered_at,o.completed_at,l.created_at) as created_at
        from public.ledger l join public.orders o on o.id=l.order_id
        where l.supplier_type='supplier' and l.supplier_id=v_id and l.supplier>0
          and l.status not in ('cancelled','reversed')
        order by coalesce(o.delivered_at,o.completed_at,l.created_at) desc limit 300) q),
    'settlements', (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc), '[]'::jsonb) from (
        select s.id, s.amount, s.orders_count, s.note, s.created_at
        from public.book_supplier_settlements s
        where s.supplier_type='supplier' and s.supplier_id=v_id
        order by s.created_at desc limit 100) q),
    'products', (select coalesce(jsonb_agg(to_jsonb(q) order by q.name), '[]'::jsonb) from (
        select p.id, coalesce(p.name,p.title) as name, p.price, p.sale_price, p.stock, p.low_stock_limit,
               p.status, p.image_path, p.supplier_share_percent
        from public.products p
        where p.supplier_type='supplier' and p.supplier_account_id=v_id and p.deleted_at is null) q)
  );
end
$fn$;

create or replace function public.alin_supplier_set_stock(p_product_id text, p_stock numeric)
returns jsonb
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $fn$
declare v_id text := public.alin_current_account_id();
begin
  if not exists (select 1 from public.accounts where id=v_id and role='supplier' and status='active' and deleted_at is null) then
    raise exception 'هذا الحساب مو حساب مورّد فعال';
  end if;
  if p_stock is null or p_stock < 0 or p_stock > 100000 then raise exception 'العدد غير صحيح'; end if;
  update public.products set stock = floor(p_stock), updated_at = now()
  where id = p_product_id and supplier_type='supplier' and supplier_account_id=v_id and deleted_at is null;
  if not found then raise exception 'هذي المادة مو مالتك'; end if;
  return jsonb_build_object('ok', true, 'id', p_product_id, 'stock', floor(p_stock));
end
$fn$;

-- 7) حسابات الموردين بلوحة الإدارة والتسوية
create or replace function public.alin_admin_supplier_balances()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public','pg_temp'
as $fn$
begin
  if not public.alin_is_finance_staff() then raise exception 'غير مصرح'; end if;
  return (select coalesce(jsonb_agg(to_jsonb(q) order by q.pending desc, q.name), '[]'::jsonb) from (
    select a.id, a.name, a.phone, a.status,
      coalesce(sum(l.supplier) filter (where l.supplier_settlement_status='pending'),0) as pending,
      coalesce(sum(l.supplier) filter (where l.supplier_settlement_status='settled'),0) as settled,
      count(l.id) filter (where l.supplier>0) as sold_count,
      count(l.id) filter (where l.supplier_settlement_status='pending' and l.supplier>0) as pending_count,
      (select count(*) from public.products p where p.supplier_type='supplier' and p.supplier_account_id=a.id and p.deleted_at is null) as products_count,
      (select max(s.created_at) from public.book_supplier_settlements s where s.supplier_type='supplier' and s.supplier_id=a.id) as last_settled_at
    from public.accounts a
    left join public.ledger l on l.supplier_type='supplier' and l.supplier_id=a.id and l.status not in ('cancelled','reversed')
    where a.role='supplier' and a.deleted_at is null
    group by a.id, a.name, a.phone, a.status) q);
end
$fn$;

create or replace function public.alin_admin_supplier_rows(p_supplier_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public','pg_temp'
as $fn$
begin
  if not public.alin_is_finance_staff() then raise exception 'غير مصرح'; end if;
  return jsonb_build_object(
    'rows', (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc), '[]'::jsonb) from (
      select l.id, o.order_number, o.title, o.qty, l.merchandise_total, l.supplier as amount,
             l.supplier_settlement_status as status, coalesce(o.delivered_at,o.completed_at,l.created_at) as created_at
      from public.ledger l join public.orders o on o.id=l.order_id
      where l.supplier_type='supplier' and l.supplier_id=p_supplier_id and l.supplier>0
        and l.status not in ('cancelled','reversed')
      order by coalesce(o.delivered_at,o.completed_at,l.created_at) desc limit 500) q),
    'settlements', (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc), '[]'::jsonb) from (
      select s.id, s.amount, s.orders_count, s.note, s.created_at
      from public.book_supplier_settlements s
      where s.supplier_type='supplier' and s.supplier_id=p_supplier_id
      order by s.created_at desc limit 200) q)
  );
end
$fn$;

create or replace function public.alin_admin_settle_supplier(p_supplier_id text, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public','extensions','pg_temp'
as $fn$
declare
  v_amount numeric := 0; v_count integer := 0; v_name text; v_settlement_id text;
  v_actor text := public.alin_current_account_id();
begin
  if not public.alin_is_finance_staff() then raise exception 'غير مصرح بتسوية حسابات الموردين'; end if;
  select name into v_name from public.accounts where id=p_supplier_id and role='supplier' and deleted_at is null;
  if not found then raise exception 'حساب المورّد غير موجود'; end if;
  perform 1 from public.ledger l
  where l.supplier_type='supplier' and l.supplier_id=p_supplier_id and l.supplier>0
    and l.supplier_settlement_status='pending' and l.status not in ('cancelled','reversed')
  for update;
  select coalesce(sum(l.supplier),0), count(*)::integer into v_amount, v_count
  from public.ledger l
  where l.supplier_type='supplier' and l.supplier_id=p_supplier_id and l.supplier>0
    and l.supplier_settlement_status='pending' and l.status not in ('cancelled','reversed');
  if v_count = 0 or v_amount <= 0 then raise exception 'ما باقي للمورّد شي غير مسدد'; end if;
  v_settlement_id := 'SPS' || replace(extensions.gen_random_uuid()::text,'-','');
  insert into public.book_supplier_settlements(id,supplier_key,supplier_type,supplier_id,supplier_name,amount,orders_count,settled_by,note)
  values (v_settlement_id, p_supplier_id, 'supplier', p_supplier_id, v_name, v_amount, v_count, v_actor,
          nullif(btrim(coalesce(p_note,'')),''));
  update public.ledger l set supplier_settlement_status='settled', supplier_settled_at=now(),
         supplier_settlement_id=v_settlement_id, updated_at=now()
  where l.supplier_type='supplier' and l.supplier_id=p_supplier_id and l.supplier>0
    and l.supplier_settlement_status='pending' and l.status not in ('cancelled','reversed');
  return jsonb_build_object('ok', true, 'settlement_id', v_settlement_id, 'supplier_id', p_supplier_id,
    'supplier_name', v_name, 'amount', v_amount, 'orders_count', v_count, 'created_at', now());
end
$fn$;

-- 8) الصلاحيات: بس الحسابات المسجلة
do $grants$
declare f text;
begin
  foreach f in array array[
    'public.alin_admin_set_account_supplier(text,boolean)',
    'public.alin_supplier_summary()',
    'public.alin_supplier_set_stock(text,numeric)',
    'public.alin_admin_supplier_balances()',
    'public.alin_admin_supplier_rows(text)',
    'public.alin_admin_settle_supplier(text,text)'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
  foreach f in array array[
    'public.alin_validate_product_supplier_config()',
    'public.alin_snapshot_product_supplier()'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
  end loop;
end
$grants$;

commit;

select case when position('v_supplier_type:=''supplier''' in
  pg_get_functiondef('public.alin_upsert_order_finance_atomic(text)'::regprocedure)) > 0
  then 'نعم، حساب المورّد جاهز' else 'لا، ما تطبق' end as result;
