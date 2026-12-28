-- 040: صفحة المورّد تشتغل ويا المندوب والإدارة
-- 1) إشعار للمورّد من يجيه طلب، ومن ينلغي طلب عليه.
-- 2) المورّد يأشر «جهّزته» أو «ما موجود عندي»، ويوصل خبر للمندوب والإدارة.
-- 3) المندوب والإدارة يشوفون اسم المورّد وتلفونه وعنوانه وحالة التجهيز.
-- ما يغيّر أي طلب أو حساب موجود. يحتاج ملف 038 قبله. ينعاد تشغيله بأمان.

begin;

alter table public.orders add column if not exists supplier_status text;
alter table public.orders add column if not exists supplier_status_at timestamptz;
alter table public.orders add column if not exists supplier_note text;
alter table public.orders drop constraint if exists orders_supplier_status_valid;
alter table public.orders add constraint orders_supplier_status_valid
  check (supplier_status is null or supplier_status in ('ready','unavailable'));

-- إرسال إشعار أعمال عن طريق خدمة إشعارات الطلبات الموجودة.
-- الخدمة ما تعرف نوع «مورّد»، فيتوجه لحسابه المحدد بنوع «مكتبة» وتترجمه الدوال الجوه.
create or replace function public.alin_supplier_flow_push(
  p_role text, p_account_id text, p_order_id text, p_order_number text,
  p_group_id text, p_title text, p_message text, p_event text)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $fn$
begin
  perform net.http_post(
    url := 'https://dgaikazhbtyjmswpyvrl.supabase.co/functions/v1/business-order-push',
    body := jsonb_build_object(
      'target_role', case when p_role = 'supplier' then 'library' else p_role end,
      'target_account_id', p_account_id, 'order_id', p_order_id, 'order_number', p_order_number,
      'checkout_group_id', p_group_id, 'event_type', p_event, 'title', p_title, 'message', p_message),
    headers := jsonb_build_object('Content-Type','application/json',
      'x-alin-internal', public.alin_internal_order_push_secret()),
    timeout_milliseconds := 30000);
exception when others then
  raise warning 'supplier push skipped: %', sqlerrm;
end
$fn$;
revoke all on function public.alin_supplier_flow_push(text,text,text,text,text,text,text,text) from public, anon, authenticated;

-- 1) طلب جديد: إشعار واحد للمورّد مهما كان عدد المواد بالطلب
create or replace function public.alin_notify_supplier_new_order()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare v_items text; v_first text;
begin
  if new.book_supplier_type is distinct from 'supplier' or new.book_supplier_account_id is null then return null; end if;
  select min(o.id), string_agg(o.title || ' × ' || coalesce(o.qty,1), '، ' order by o.id)
    into v_first, v_items
  from public.orders o
  where o.book_supplier_type = 'supplier' and o.book_supplier_account_id = new.book_supplier_account_id
    and (o.id = new.id or (new.checkout_group_id is not null and o.checkout_group_id = new.checkout_group_id));
  if v_first is distinct from new.id then return null; end if;
  perform public.alin_supplier_flow_push('supplier', new.book_supplier_account_id, new.id, new.order_number,
    new.checkout_group_id, 'طلب جديد للتجهيز', left(v_items, 400), 'supplier_new_order');
  return null;
end
$fn$;
revoke all on function public.alin_notify_supplier_new_order() from public, anon, authenticated;

drop trigger if exists orders_notify_supplier_new on public.orders;
create constraint trigger orders_notify_supplier_new
  after insert on public.orders
  deferrable initially deferred
  for each row execute function public.alin_notify_supplier_new_order();

-- إلغاء: يبلغ المورّد، وإذا جان مأشر «ما موجود» ما يرجع المخزون اللي هو مو موجود أصلاً
create or replace function public.alin_supplier_order_closed()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare v_units numeric;
begin
  if new.book_supplier_type is distinct from 'supplier' or new.book_supplier_account_id is null then return null; end if;
  if new.status in ('cancelled','rejected') and old.status not in ('cancelled','rejected') then
    if new.supplier_status = 'unavailable' and old.stock_restored_at is null and new.stock_restored_at is not null then
      v_units := coalesce(new.stock_units, new.qty, 1);
      if new.product_variant_id is not null then
        update public.product_variants set stock = greatest(stock - v_units, 0) where id = new.product_variant_id;
      else
        update public.products set stock = greatest(stock - v_units, 0) where id = new.item_id;
      end if;
    end if;
    if coalesce(new.supplier_status,'') <> 'unavailable' then
      perform public.alin_supplier_flow_push('supplier', new.book_supplier_account_id, new.id, new.order_number,
        new.checkout_group_id, 'انلغى طلب', 'لا تجهّزه: ' || coalesce(new.title,'') || ' × ' || coalesce(new.qty,1), 'supplier_order_cancelled');
    end if;
  end if;
  return null;
end
$fn$;
revoke all on function public.alin_supplier_order_closed() from public, anon, authenticated;

drop trigger if exists orders_supplier_closed on public.orders;
create trigger orders_supplier_closed
  after update of status on public.orders
  for each row execute function public.alin_supplier_order_closed();

-- 2) المورّد يأشر حالة التجهيز
create or replace function public.alin_supplier_set_order_status(
  p_order_id text, p_status text, p_stop_product boolean default true, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_id text := public.alin_current_account_id();
  o public.orders%rowtype;
  v_status text := nullif(nullif(btrim(coalesce(p_status,'')),''),'pending');
  v_name text; v_courier text;
begin
  select name into v_name from public.accounts
  where id = v_id and role = 'supplier' and status = 'active' and deleted_at is null;
  if not found then raise exception 'هذا الحساب مو حساب مورّد فعال'; end if;
  if v_status is not null and v_status not in ('ready','unavailable') then raise exception 'الحالة غير صحيحة'; end if;
  select * into o from public.orders where id = p_order_id for update;
  if not found or o.book_supplier_type is distinct from 'supplier' or o.book_supplier_account_id is distinct from v_id then
    raise exception 'هذا الطلب مو مالتك';
  end if;
  if o.status in ('completed','cancelled','rejected') then raise exception 'الطلب انتهى وما يتغير'; end if;
  if o.status in ('picked_up','out_for_delivery') then raise exception 'المندوب استلم الطلب، ما يتغير'; end if;
  if o.supplier_status is not distinct from v_status then return jsonb_build_object('ok',true,'supplier_status',v_status); end if;

  perform set_config('alin.internal_order_transition','on',true);
  update public.orders set supplier_status = v_status,
    supplier_status_at = case when v_status is null then null else now() end,
    supplier_note = case when v_status is null then null else nullif(left(btrim(coalesce(p_note,'')),200),'') end
  where id = o.id;
  perform set_config('alin.internal_order_transition','off',true);

  if v_status = 'unavailable' and p_stop_product then
    if o.product_variant_id is not null then
      update public.product_variants set stock = 0 where id = o.product_variant_id;
    else
      update public.products set stock = 0, updated_at = now()
      where id = o.item_id and supplier_account_id = v_id;
    end if;
  end if;

  v_courier := coalesce(o.courier_id, o.delegate_id);
  if v_status = 'unavailable' then
    perform public.alin_supplier_flow_push('admin', null, o.id, o.order_number, o.checkout_group_id,
      'مادة ما موجودة عند المورّد', v_name || ': ' || coalesce(o.title,'') || ' × ' || coalesce(o.qty,1)
      || '، للطالب ' || coalesce(o.student_name,'') || '. اتصل بيه قبل ما يتحرك المندوب.', 'supplier_unavailable');
  end if;
  if v_status is not null and v_courier is not null then
    perform public.alin_supplier_flow_push('courier', v_courier, o.id, o.order_number, o.checkout_group_id,
      case when v_status = 'ready' then 'الطلب جاهز عند المورّد' else 'لا تروح للمورّد' end,
      v_name || case when v_status = 'ready' then ' جهّز: ' else ' ما عنده: ' end || coalesce(o.title,'') || ' × ' || coalesce(o.qty,1),
      'supplier_' || v_status);
  end if;
  return jsonb_build_object('ok', true, 'supplier_status', v_status);
end
$fn$;

-- 3) معلومات المورّد للإدارة وللمندوب صاحب الطلب بس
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
    'supplier_status_at', o.supplier_status_at, 'supplier_note', o.supplier_note)), '[]'::jsonb)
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
    'public.alin_supplier_set_order_status(text,text,boolean,text)',
    'public.alin_supplier_order_info(text[])'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
end
$grants$;

-- صفحة المورّد ترجع حالة التجهيز
do $patch$
declare v_def text := pg_get_functiondef('public.alin_supplier_summary()'::regprocedure);
begin
  if position('o.supplier_status' in v_def) = 0 then
    if position('o.status, o.created_at, o.product_variant_name' in v_def) = 0 then
      raise exception 'شكل دالة المورّد مختلف عن المتوقع، ما تغيّر أي شي. أرسل هذي الرسالة حتى أراجعها';
    end if;
    execute replace(v_def, 'o.status, o.created_at, o.product_variant_name',
      'o.status, o.supplier_status, o.supplier_note, o.created_at, o.product_variant_name');
  end if;
end
$patch$;

-- 4) نظام الإشعارات يقبل حساب المورّد: يضيفه يم «printer» بقوائم الأنواع المسموحة
do $roles$
declare fn record; v_def text; v_new text;
  v_scope constant text := '(n.role=v_role and n.account_id=v_account)';
begin
  for fn in
    select p.oid, p.proname from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.proname in (
      'alin_register_business_web_push','alin_business_web_push_targets','alin_register_business_fcm_token',
      'alin_business_fcm_push_targets',
      'alin_business_notifications','alin_business_notification_unread_count',
      'alin_business_notification_mark_read','alin_business_notifications_mark_all')
  loop
    v_def := pg_get_functiondef(fn.oid);
    v_new := v_def;
    if position('''supplier''' in v_new) = 0 then
      v_new := regexp_replace(v_new, '(\min\s*\([^()]*''printer'')([^()]*\))', '\1,''supplier''\2', 'gi');
    end if;
    -- إشعار المورّد محفوظ بنوع «library» على حسابه المحدد
    if position('n.role=''library'' and v_role=''supplier''' in v_new) = 0 then
      v_new := replace(v_new, v_scope,
        '(n.role=v_role and n.account_id=v_account) or (n.role=''library'' and v_role=''supplier'' and n.account_id=v_account)');
    end if;
    if fn.proname = 'alin_business_web_push_targets' and position('s.account_role=''supplier''' in v_new) = 0 then
      v_new := replace(v_new, 'and s.account_role=lower(p_role)',
        'and (s.account_role=lower(p_role) or (lower(p_role)=''library'' and s.account_role=''supplier'' and s.account_id=p_account_id))');
    end if;
    -- نفس الشي لتطبيق اللوحة على التلفون
    if fn.proname = 'alin_business_fcm_push_targets' and position('.account_role=''supplier''' in v_new) = 0 then
      v_new := regexp_replace(v_new, '(\w+)\.account_role\s*=\s*lower\(p_role\)',
        '(\1.account_role=lower(p_role) or (lower(p_role)=''library'' and \1.account_role=''supplier'' and \1.account_id=p_account_id))', 'g');
    end if;
    if v_new is distinct from v_def then execute v_new; end if;
  end loop;
end
$roles$;

commit;

select
  case when to_regprocedure('public.alin_supplier_set_order_status(text,text,boolean,text)') is not null
    and position('o.supplier_status' in pg_get_functiondef('public.alin_supplier_summary()'::regprocedure)) > 0
    then 'نعم' else 'لا' end as "أزرار المورّد",
  case when (select bool_and(position('''supplier''' in pg_get_functiondef(p.oid)) > 0) from pg_proc p
    where p.pronamespace='public'::regnamespace and p.proname in ('alin_register_business_web_push','alin_business_web_push_targets'))
    then 'نعم' else 'لا' end as "إشعار التلفون",
  case when (select bool_and(position('v_role=''supplier''' in pg_get_functiondef(p.oid)) > 0) from pg_proc p
    where p.pronamespace='public'::regnamespace and p.proname in ('alin_business_notifications','alin_business_notification_unread_count'))
    then 'نعم' else 'لا' end as "جرس الإشعارات",
  case when (select bool_and(position('''supplier''' in pg_get_functiondef(p.oid)) > 0) from pg_proc p
    where p.pronamespace='public'::regnamespace and p.proname in ('alin_register_business_fcm_token','alin_business_fcm_push_targets'))
    then 'نعم' else 'لا' end as "إشعار التطبيق";
