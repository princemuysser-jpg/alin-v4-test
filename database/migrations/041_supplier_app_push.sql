-- 041: إشعار الطلب يوصل للمورّد على تطبيق لوحة التحكم حتى لو مسدود.
-- يحتاج 040 قبله. إشعار المورّد يتوجه لحسابه المحدد بنوع «مكتبة»، فهنا يقبل جهازه.
-- الإرسال العام للمكتبات (بدون حساب محدد) ما يوصل للمورّدين. ينعاد تشغيله بأمان.

begin;

create or replace function public.alin_business_fcm_push_targets(p_role text, p_account_id text default null::text)
returns table(id bigint, token text)
language sql
stable security definer
set search_path to 'public', 'private', 'pg_temp'
as $function$
  select t.id,t.token
  from private.fcm_push_tokens t
  where t.status='active'
    and (
      t.account_role=(case when lower(btrim(coalesce(p_role,'')))='delegate' then 'courier' else lower(btrim(coalesce(p_role,''))) end)
      or (lower(btrim(coalesce(p_role,'')))='library' and t.account_role='supplier'
          and nullif(btrim(coalesce(p_account_id,'')),'') is not null)
    )
    and (nullif(btrim(coalesce(p_account_id,'')),'') is null or t.account_id=p_account_id)
  order by t.last_seen_at desc
$function$;

revoke all on function public.alin_business_fcm_push_targets(text,text) from public, anon, authenticated;
grant execute on function public.alin_business_fcm_push_targets(text,text) to service_role;

commit;

select case when position('''supplier''' in pg_get_functiondef('public.alin_business_fcm_push_targets(text,text)'::regprocedure)) > 0
  and not has_function_privilege('anon','public.alin_business_fcm_push_targets(text,text)','execute')
  then 'نعم' else 'لا' end as "إشعار التطبيق";
