-- 037: أقل مبلغ لطلب القرطاسية والهدايا.
-- إذا الطلب كله قرطاسية وهدايا (ما بيه ملزمة ولا كتاب) ومجموع سعرها أقل من الحد،
-- الطلب ما ينقبل ويطلع للطالب رسالة بشكد باقي.
-- الحد ينحفظ بالإعداد min_product_order، والصفر يطفيه.
-- يشتغل على كل الطلبات: الموقع والتطبيق، حتى النسخ القديمة من التطبيق.

insert into public.settings (key, value) values ('min_product_order', '7000')
on conflict (key) do update set value = excluded.value, updated_at = now();

create or replace function public.alin_check_min_product_order()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_min numeric := public.alin_setting_numeric('min_product_order', 0);
  v_sub numeric;
  v_study boolean;
begin
  if v_min <= 0 or new.kind is distinct from 'product'
     or coalesce(new.status, '') in ('cancelled', 'canceled', 'rejected') then
    return null;
  end if;

  select coalesce(sum(coalesce(o.unit_price, 0) * greatest(coalesce(o.qty, 1), 1))
                    filter (where o.kind = 'product'), 0),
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
$$;

revoke execute on function public.alin_check_min_product_order() from public, anon;

-- يفحص بعد ما تنضاف كل غراض الطلب، قبل ما ينحفظ.
drop trigger if exists orders_min_product_order on public.orders;
create constraint trigger orders_min_product_order
  after insert on public.orders
  deferrable initially deferred
  for each row execute function public.alin_check_min_product_order();

select key, value from public.settings where key = 'min_product_order';
