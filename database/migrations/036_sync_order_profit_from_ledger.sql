-- 036: يطابق أرباح الطلب مع القيد المالي (القيد هو المرجع لأنه متوازن).
-- لكينا طلب واحد (AL-260908063146-01-1e38) ربح المنصة بيه أقل من قيده بـ1,750.
-- يصلح أي طلب يختلف عن قيده، وما يلمس القيود نفسها.
begin;
select set_config('alin.internal_order_transition','on',true);

with fixed as (
  update public.orders o set
    platform_profit = l.admin,
    teacher_profit = l.teacher,
    library_profit = l.library,
    delegate_profit = l.delegate,
    courier_profit = l.delegate
  from public.ledger l
  where l.order_id = o.id
    and coalesce(l.status,'') not in ('cancelled','reversed')
    and (abs(coalesce(o.platform_profit,0) - coalesce(l.admin,0)) > 1
      or abs(coalesce(o.teacher_profit,0) - coalesce(l.teacher,0)) > 1
      or abs(coalesce(o.library_profit,0) - coalesce(l.library,0)) > 1
      or abs(coalesce(o.delegate_profit,0) - coalesce(l.delegate,0)) > 1)
  returning o.order_number
)
select count(*) as fixed_orders, string_agg(order_number, '، ') as numbers from fixed;

select set_config('alin.internal_order_transition','off',true);
commit;
