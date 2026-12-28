-- 039: البيع بالسيت (مفرد وجملة) + تصليح حد أقل طلب للقرطاسية.
-- 1) الطلب اللي بالسيت ينكتب بعنوانه «(سيت 12 قطعة)»، حتى يطلع واضح للمندوب والمورّد
--    والوصل والإشعار، وما ينطون قطعة وحدة بدل السيت.
-- 2) صفحة المورّد تعرف عدد القطع بالسيت.
-- 3) حد أقل طلب (037) جان يفحص نوع «منتج» بس، والقرطاسية والهدايا تنحفظ بأنواعها الخاصة،
--    فما جان ينطبق عليها. هسه يشملهن.
-- ما يغيّر أي طلب موجود.

begin;

create or replace function public.alin_mark_pack_order_title()
returns trigger
language plpgsql
set search_path to 'public','pg_temp'
as $fn$
begin
  if new.purchase_type = 'pack' and coalesce(new.pack_size,0) >= 2
     and position('(سيت ' in coalesce(new.title,'')) = 0 then
    new.title := btrim(coalesce(new.title,'')) || ' (سيت ' || new.pack_size || ' قطعة)';
  end if;
  return new;
end
$fn$;
revoke execute on function public.alin_mark_pack_order_title() from public, anon;

drop trigger if exists orders_mark_pack_title on public.orders;
create trigger orders_mark_pack_title
  before insert on public.orders
  for each row execute function public.alin_mark_pack_order_title();

do $patch$
declare f regprocedure; v_def text;
begin
  foreach f in array array[
    'public.alin_supplier_summary()'::regprocedure,
    'public.alin_admin_supplier_rows(text)'::regprocedure
  ] loop
    v_def := pg_get_functiondef(f);
    if position('o.pack_size' in v_def) > 0 then continue; end if;
    if position('o.title, o.qty,' in v_def) = 0 then
      raise exception 'شكل دالة المورّد مختلف عن المتوقع، ما تغيّر أي شي. أرسل هذي الرسالة حتى أراجعها';
    end if;
    execute replace(v_def, 'o.title, o.qty,', 'o.title, o.qty, o.pack_size,');
  end loop;
end
$patch$;

create or replace function public.alin_check_min_product_order()
returns trigger
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_min numeric := public.alin_setting_numeric('min_product_order', 0);
  v_sub numeric;
  v_study boolean;
begin
  if v_min <= 0 or coalesce(new.kind,'') not in ('product','stationery','gift')
     or coalesce(new.status, '') in ('cancelled', 'canceled', 'rejected') then
    return null;
  end if;

  select coalesce(sum(coalesce(o.unit_price, 0) * greatest(coalesce(o.qty, 1), 1))
                    filter (where o.kind in ('product','stationery','gift')), 0),
         coalesce(bool_or(o.kind in ('booklet', 'book')), false)
    into v_sub, v_study
  from public.orders o
  where o.id = new.id
     or (new.checkout_group_id is not null and o.checkout_group_id = new.checkout_group_id);

  if v_study or v_sub >= v_min then
    return null;
  end if;

  raise exception 'أقل طلب للقرطاسية والهدايا % د.ع. ضيف غراض بـ% د.ع بعد، أو اطلبها ويا ملزمة.',
    to_char(v_min, 'FM999,999,999'), to_char(v_min - v_sub, 'FM999,999,999')
    using errcode = 'P0001';
end;
$fn$;
revoke execute on function public.alin_check_min_product_order() from public, anon;

commit;

select case when
    exists (select 1 from pg_trigger where tgname = 'orders_mark_pack_title' and not tgisinternal)
    and position('stationery' in pg_get_functiondef('public.alin_check_min_product_order()'::regprocedure)) > 0
    and position('o.pack_size' in pg_get_functiondef('public.alin_supplier_summary()'::regprocedure)) > 0
  then 'نعم، السيت والحد الأدنى جاهزين' else 'لا، ما تطبق' end as result;
