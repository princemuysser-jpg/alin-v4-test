-- ALIN — let the administration hand a courier-rejected delivery to another courier.
-- Adds one function only. No table, policy or existing function is changed, and no
-- existing order is touched until an administrator uses the new button.
--
-- The whole checkout group is handled in one transaction: if the new courier cannot
-- take the area or a product is out of stock, nothing changes.

begin;

-- An older copy with a different return type would block CREATE OR REPLACE.
drop function if exists public.alin_admin_reassign_rejected_order(text,text);

create or replace function public.alin_admin_reassign_rejected_order(
  p_order_id text,
  p_courier_id text
)
returns jsonb
language plpgsql
security definer
set search_path to 'public','extensions','pg_temp'
as $function$
declare
  v_seed public.orders%rowtype;
  o public.orders%rowtype;
  v_actor text:=public.alin_current_account_id();
  v_role text:=public.alin_current_role();
  v_courier_id text:=nullif(btrim(coalesce(p_courier_id,'')),'');
  v_group_id text;
  v_request_key text;
  v_units numeric;
  v_retake boolean;
  v_note text;
  v_ids text[]:='{}';
  v_id text;
  v_results jsonb:='[]'::jsonb;
begin
  if not public.alin_is_finance_staff() then
    raise exception 'هذه العملية متاحة للإدارة فقط';
  end if;
  if v_courier_id is null then raise exception 'اختر المندوب الجديد'; end if;

  select * into v_seed from public.orders where id=p_order_id;
  if not found then raise exception 'الطلب غير موجود'; end if;
  if v_seed.fulfillment_type<>'home_delivery' then
    raise exception 'طلب الاستلام من المكتبة لا يقبل تعيين مندوب';
  end if;
  if v_seed.student_phone='محذوف' then
    raise exception 'حذف الطالب حسابه، لا يمكن إعادة فتح هذا الطلب';
  end if;

  v_group_id:=nullif(btrim(coalesce(v_seed.checkout_group_id,'')),'');
  v_request_key:=nullif(btrim(coalesce(v_seed.checkout_request_key,'')),'');

  for o in
    select * from public.orders r
    where r.status='rejected'
      and case
        when v_group_id is not null then r.checkout_group_id=v_group_id
        when v_request_key is not null then r.checkout_request_key=v_request_key
        else r.id=v_seed.id
      end
    order by r.created_at,r.id
    for update
  loop
    if exists(select 1 from public.ledger l where l.order_id=o.id) then
      raise exception 'الطلب % عنده قيد مالي ولا يمكن إعادة فتحه',o.order_number;
    end if;

    -- The rejection returned these units to stock. Take them again.
    v_retake:=o.kind<>'booklet' and not o.stock_reserved and o.stock_restored_at is not null;
    if v_retake then
      -- Read through jsonb: older databases may not have the stock_units column.
      v_units:=coalesce(nullif(to_jsonb(o)->>'stock_units','')::numeric,o.qty);
      if o.product_variant_id is not null then
        update public.product_variants set stock=stock-v_units
        where id=o.product_variant_id and product_id=o.item_id and stock>=v_units;
      else
        update public.products set stock=stock-v_units
        where id=o.item_id and stock>=v_units;
      end if;
      if not found then raise exception 'الكمية غير متوفرة حالياً: %',o.title; end if;
    end if;

    v_note:='إعادة فتح بعد رفض المندوب'
      ||coalesce(': '||nullif(btrim(coalesce(o.cancellation_reason,'')),''),'');

    perform set_config('alin.internal_order_transition','on',true);
    update public.orders set
      status='pending_admin',
      assignment_status='pending_admin',
      courier_id=null,
      delegate_id=null,
      assigned_at=null,
      accepted_at=null,
      picked_up_at=null,
      out_for_delivery_at=null,
      rejected_at=null,
      cancelled_at=null,
      cancellation_reason=null,
      payment_status='cod_pending',
      stock_reserved=case when v_retake then true else stock_reserved end,
      stock_restored_at=case when v_retake then null else stock_restored_at end,
      settlement_cancelled=false,
      status_history=coalesce(status_history,'[]'::jsonb)||jsonb_build_array(jsonb_build_object(
        'status','pending_admin','at',now(),'by',coalesce(v_actor,'system'),
        'role',coalesce(v_role,'system'),'reason',v_note
      )),
      updated_at=now()
    where id=o.id;
    perform set_config('alin.internal_order_transition','off',true);

    insert into public.order_timeline(order_id,status,actor_id,actor_role,reason,meta)
    values(o.id,'pending_admin',v_actor,coalesce(v_role,'admin'),v_note,
      jsonb_build_object('previous_courier_id',coalesce(o.courier_id,o.delegate_id)));

    v_ids:=v_ids||o.id;
  end loop;

  if coalesce(array_length(v_ids,1),0)=0 then
    raise exception 'الطلب ليس مرفوضاً حتى يُحوّل لمندوب آخر';
  end if;

  -- The existing assignment rules still decide: active courier and matching area.
  foreach v_id in array v_ids loop
    v_results:=v_results||jsonb_build_array(
      public.alin_admin_assign_order(v_id,v_courier_id,null)
    );
  end loop;

  return jsonb_build_object(
    'ok',true,
    'order_ids',to_jsonb(v_ids),
    'count',array_length(v_ids,1),
    'results',v_results
  );
end
$function$;

revoke all on function public.alin_admin_reassign_rejected_order(text,text) from public,anon;
grant execute on function public.alin_admin_reassign_rejected_order(text,text) to authenticated;

commit;
