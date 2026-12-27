-- 035: خصم الكوبون يكون من حصة المنصة فقط.
-- قبل: حصة المدرس (والمكتبة ومورد الكتاب) تنحسب من سعر المادة بعد الخصم،
-- فالمدرس جان يتحمل جزء من الكوبون.
-- بعد: الحصص تنحسب من السعر قبل الخصم، والمنصة تتحمل الخصم كامل.
-- إذا الخصم أكبر من حصة المنصة كلها، الحصص تنقص بقدر الباقي حتى ما يصير مجموعها أكثر من المبلغ المستلم.
--
-- يعدل الدالة الموجودة بقاعدة البيانات نفسها (مو نسخة قديمة منها)، ويوقف بدون أي تغيير إذا شكلها مختلف.
-- الطلبات اللي حساباتها انقفلت قبل ما تتأثر.

do $migration$
declare
  v_def text;
  v_new text;
  v_gross constant text := '(v_merchandise+greatest(coalesce(o.discount,0),0))';
begin
  v_def := pg_get_functiondef('public.alin_upsert_order_finance_atomic(text)'::regprocedure);

  if position('v_teacher:=round(v_merchandise*v_teacher_pct/100);' in v_def) = 0
     or position('v_supplier:=round(v_merchandise*o.book_supplier_share_percent/100);' in v_def) = 0
     or position('round(v_merchandise*least(greatest(v_library_pct,0),100)/100)' in v_def) = 0 then
    if position(v_gross in v_def) > 0 then
      raise notice 'التعديل مطبق من قبل، ما تغيّر شي';
      return;
    end if;
    raise exception 'شكل دالة الحسابات مختلف عن المتوقع، ما تغيّر أي شي. أرسل هذي الرسالة حتى أراجعها';
  end if;

  v_new := v_def;
  v_new := replace(v_new,
    'v_teacher:=round(v_merchandise*v_teacher_pct/100);',
    'v_teacher:=least(v_merchandise,round(' || v_gross || '*v_teacher_pct/100));');
  v_new := replace(v_new,
    'v_supplier:=round(v_merchandise*o.book_supplier_share_percent/100);',
    'v_supplier:=least(v_merchandise,round(' || v_gross || '*o.book_supplier_share_percent/100));');
  v_new := replace(v_new,
    'round(v_merchandise*least(greatest(v_library_pct,0),100)/100)',
    'round(' || v_gross || '*least(greatest(v_library_pct,0),100)/100)');

  execute v_new;
  raise notice 'تم: خصم الكوبون صار من حصة المنصة';
end
$migration$;

-- تأكيد: لازم تطلع «نعم»
select case when position('greatest(coalesce(o.discount,0),0)' in
  pg_get_functiondef('public.alin_upsert_order_finance_atomic(text)'::regprocedure)) > 0
  then 'نعم، الخصم صار من حصة المنصة' else 'لا، ما تطبق' end as result;
