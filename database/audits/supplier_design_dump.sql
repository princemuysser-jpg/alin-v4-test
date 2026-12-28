-- قراءة فقط: يجيب شكل الدوال والجداول اللي يحتاجها حساب «المورّد»، حتى أبنيه على النسخة الحقيقية.
select (jsonb_build_object(
  'functions', (
    select jsonb_object_agg(p.proname, pg_get_functiondef(p.oid))
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname in (
      'alin_upsert_order_finance_atomic',
      'alin_classify_and_snapshot_book_order',
      'alin_protect_book_finance_snapshot',
      'alin_validate_book_supplier_config',
      'alin_admin_book_supplier_balances',
      'alin_admin_settle_book_supplier',
      'alin_printer_finance_summary',
      'alin_current_account_id',
      'alin_is_finance_staff'
    )
  ),
  'functions_mentioning_printer', (
    select jsonb_agg(p.proname order by p.proname)
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.prosrc ilike '%''printer''%'
  ),
  'constraints', (
    select jsonb_object_agg(c.conrelid::regclass::text || '.' || c.conname, pg_get_constraintdef(c.oid))
    from pg_constraint c
    where c.conrelid in ('public.accounts'::regclass, 'public.settlements'::regclass, 'public.ledger'::regclass,
                         'public.products'::regclass, 'public.orders'::regclass, 'public.book_supplier_settlements'::regclass)
      and c.contype = 'c'
  ),
  'policies', (
    select jsonb_agg(jsonb_build_object('table', tablename, 'name', policyname, 'cmd', cmd, 'using', qual, 'check', with_check))
    from pg_policies
    where schemaname = 'public' and tablename in ('orders', 'ledger', 'products', 'book_supplier_settlements', 'order_items')
  ),
  'columns', (
    select jsonb_object_agg(table_name, cols) from (
      select table_name, jsonb_agg(column_name order by ordinal_position) as cols
      from information_schema.columns
      where table_schema = 'public' and table_name in ('products', 'orders', 'ledger', 'book_supplier_settlements', 'accounts')
      group by table_name
    ) t
  ),
  'triggers', (
    select jsonb_agg(c.relname || ': ' || t.tgname || ' → ' || p.proname order by c.relname, t.tgname)
    from pg_trigger t join pg_proc p on p.oid = t.tgfoid join pg_class c on c.oid = t.tgrelid
    where c.relname in ('products', 'ledger', 'book_supplier_settlements') and not t.tgisinternal
  )
))::text as supplier_design;
