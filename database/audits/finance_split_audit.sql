-- فحص توزيع الأرباح (قراءة فقط، ما يغيّر أي شي بالبيانات)
-- يشيك: توازن القيود، الطلبات المكتملة بدون قيد، أجرة المندوب المكررة بالطلب الواحد،
-- الخصومات اللي تنقص من حق المدرس، ودفعات المدرسين والمندوبين.
with
active_ledger as (
  select l.*, o.kind, o.discount, o.fulfillment_type, o.checkout_group_id,
         o.courier_fee as order_courier_fee, o.status as order_status,
         o.platform_profit, o.teacher_profit, o.library_profit, o.delegate_profit,
         o.booklet_teacher_share_percent, o.booklet_library_share_percent, o.booklet_platform_share_percent
  from public.ledger l
  join public.orders o on o.id = l.order_id
  where coalesce(l.status,'') not in ('cancelled','reversed')
),
unbalanced as (
  select order_number, total, admin, teacher, library, delegate, coalesce(supplier,0) as supplier,
         total - (coalesce(admin,0)+coalesce(teacher,0)+coalesce(library,0)+coalesce(delegate,0)+coalesce(supplier,0)) as diff
  from active_ledger
  where abs(total - (coalesce(admin,0)+coalesce(teacher,0)+coalesce(library,0)+coalesce(delegate,0)+coalesce(supplier,0))) > 1
),
no_ledger as (
  select o.order_number, o.kind, o.total, o.updated_at
  from public.orders o
  where o.status = 'completed'
    and not exists (select 1 from public.ledger l where l.order_id = o.id)
),
ledger_on_cancelled as (
  select order_number, order_status, total from active_ledger
  where order_status in ('cancelled','rejected')
),
order_mismatch as (
  select order_number,
         coalesce(platform_profit,0) - coalesce(admin,0) as platform_diff,
         coalesce(teacher_profit,0) - coalesce(teacher,0) as teacher_diff,
         coalesce(library_profit,0) - coalesce(library,0) as library_diff,
         coalesce(delegate_profit,0) - coalesce(delegate,0) as courier_diff
  from active_ledger
  where abs(coalesce(platform_profit,0) - coalesce(admin,0)) > 1
     or abs(coalesce(teacher_profit,0) - coalesce(teacher,0)) > 1
     or abs(coalesce(library_profit,0) - coalesce(library,0)) > 1
     or abs(coalesce(delegate_profit,0) - coalesce(delegate,0)) > 1
),
groups as (
  select checkout_group_id,
         count(*) as rows,
         count(*) filter (where coalesce(courier_fee,0) > 0) as courier_fee_rows,
         count(*) filter (where coalesce(delivery_fee,0) > 0) as delivery_fee_rows,
         coalesce(sum(courier_fee),0) as courier_fee_sum,
         coalesce(max(courier_fee),0) as courier_fee_max,
         min(order_number) as first_order
  from public.orders
  where fulfillment_type = 'home_delivery' and checkout_group_id is not null
    and status not in ('cancelled','rejected')
  group by checkout_group_id
  having count(*) > 1
),
dup_courier as (
  select * from groups where courier_fee_rows > 1 or delivery_fee_rows > 1
),
dup_courier_paid as (
  select o.checkout_group_id, count(*) as ledger_rows_with_fee, sum(l.delegate) as paid, max(l.delegate) as max_one
  from public.ledger l join public.orders o on o.id = l.order_id
  where coalesce(l.status,'') not in ('cancelled','reversed')
    and o.fulfillment_type = 'home_delivery' and o.checkout_group_id is not null
    and coalesce(l.delegate,0) > 0
  group by o.checkout_group_id
  having count(*) > 1
),
courier_over_total as (
  select order_number, total, delegate, collector_debt from active_ledger
  where coalesce(delegate,0) > total
),
platform_negative as (
  select order_number, total, teacher, library, delegate, coalesce(supplier,0) as supplier
  from active_ledger
  where total - coalesce(teacher,0) - coalesce(library,0) - coalesce(delegate,0) - coalesce(supplier,0) < -1
),
booklet_discounts as (
  select count(*) as orders,
         coalesce(sum(discount),0) as discount_total,
         coalesce(round(sum(discount * coalesce(booklet_teacher_share_percent,0) / 100)),0) as teacher_part
  from active_ledger
  where kind = 'booklet' and coalesce(discount,0) > 0
),
booklet_no_teacher as (
  select order_number, teacher from active_ledger
  where kind = 'booklet' and (teacher_id is null or teacher_id = '')
),
home_booklet_library_share as (
  select count(*) as orders,
         coalesce(round(sum(merchandise_total * coalesce(booklet_library_share_percent,0) / 100)),0) as to_platform
  from active_ledger
  where kind = 'booklet' and fulfillment_type = 'home_delivery'
),
courier_fee_fallback as (
  select count(*) as orders from active_ledger
  where fulfillment_type = 'home_delivery' and order_courier_fee is null
),
teacher_balance as (
  select a.id, a.name,
         coalesce((select sum(l.teacher) from active_ledger l where l.teacher_id = a.id),0) as earned,
         coalesce((select sum(t.amount) from public.teacher_settlements t
                   where t.teacher_id = a.id and coalesce(t.status,'') not in ('cancelled','reversed','void')),0) as paid_teacher_table,
         coalesce((select sum(s.amount) from public.settlements s
                   where s.party_role = 'teacher' and s.party_id = a.id and coalesce(s.status,'') in ('paid','received')),0) as paid_settlements
  from public.accounts a
  where a.role = 'teacher' and a.deleted_at is null
),
courier_balance as (
  select a.id, a.name,
         coalesce((select sum(l.delegate) from active_ledger l where l.delegate_id = a.id or l.courier_id = a.id),0) as earned,
         coalesce((select sum(l.collector_debt) from active_ledger l
                   where (l.collector_id = a.id) and l.collector_role = 'delegate'),0) as owes_platform,
         coalesce((select sum(s.amount) from public.settlements s
                   where s.party_role in ('delegate','courier') and s.party_id = a.id and coalesce(s.status,'') in ('paid','received')),0) as settled
  from public.accounts a
  where a.role in ('delegate','courier') and a.deleted_at is null
)
select jsonb_pretty(jsonb_build_object(
  'totals', (select jsonb_build_object(
      'orders', count(*), 'sales', coalesce(sum(total),0), 'platform', coalesce(sum(admin),0),
      'teachers', coalesce(sum(teacher),0), 'libraries', coalesce(sum(library),0),
      'couriers', coalesce(sum(delegate),0), 'suppliers', coalesce(sum(supplier),0)) from active_ledger),
  '1_unbalanced', jsonb_build_object('count', (select count(*) from unbalanced),
      'diff_sum', (select coalesce(sum(diff),0) from unbalanced),
      'samples', (select coalesce(jsonb_agg(to_jsonb(u)),'[]') from (select * from unbalanced limit 5) u)),
  '2_completed_without_ledger', jsonb_build_object('count', (select count(*) from no_ledger),
      'samples', (select coalesce(jsonb_agg(to_jsonb(n)),'[]') from (select * from no_ledger limit 5) n)),
  '3_ledger_on_cancelled', (select count(*) from ledger_on_cancelled),
  '4_order_vs_ledger_mismatch', jsonb_build_object('count', (select count(*) from order_mismatch),
      'samples', (select coalesce(jsonb_agg(to_jsonb(m)),'[]') from (select * from order_mismatch limit 5) m)),
  '5_multi_item_delivery', jsonb_build_object(
      'groups', (select count(*) from groups),
      'groups_fee_on_many_rows', (select count(*) from dup_courier),
      'extra_courier_fee', (select coalesce(sum(courier_fee_sum - courier_fee_max),0) from dup_courier),
      'groups_courier_paid_many_times', (select count(*) from dup_courier_paid),
      'extra_paid_to_courier', (select coalesce(sum(paid - max_one),0) from dup_courier_paid),
      'samples', (select coalesce(jsonb_agg(to_jsonb(d)),'[]') from (select * from dup_courier limit 5) d)),
  '6_courier_fee_above_total', jsonb_build_object('count', (select count(*) from courier_over_total),
      'unrecorded_for_courier', (select coalesce(sum(delegate - total),0) from courier_over_total),
      'samples', (select coalesce(jsonb_agg(to_jsonb(c)),'[]') from (select * from courier_over_total limit 5) c)),
  '7_platform_share_negative', jsonb_build_object('count', (select count(*) from platform_negative),
      'samples', (select coalesce(jsonb_agg(to_jsonb(p)),'[]') from (select * from platform_negative limit 5) p)),
  '8_booklet_coupons', (select to_jsonb(b) from booklet_discounts b),
  '9_booklet_without_teacher', jsonb_build_object('count', (select count(*) from booklet_no_teacher),
      'teacher_money', (select coalesce(sum(teacher),0) from booklet_no_teacher)),
  '10_home_booklets_library_share_to_platform', (select to_jsonb(h) from home_booklet_library_share h),
  '11_delivery_orders_without_courier_fee', (select orders from courier_fee_fallback),
  '12_teachers', (select coalesce(jsonb_agg(to_jsonb(t) order by t.earned desc),'[]') from teacher_balance t),
  '13_couriers', (select coalesce(jsonb_agg(to_jsonb(c) order by c.earned desc),'[]') from courier_balance c),
  'functions_using_courier_fee', (select coalesce(jsonb_agg(p.proname order by p.proname),'[]')
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.prosrc ilike '%courier_fee%'),
  'triggers_on_orders', (select coalesce(jsonb_agg(t.tgname || ' → ' || p.proname order by t.tgname),'[]')
      from pg_trigger t join pg_proc p on p.oid = t.tgfoid
      where t.tgrelid = 'public.orders'::regclass and not t.tgisinternal)
)) as audit;
