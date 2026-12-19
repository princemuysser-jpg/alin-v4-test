-- 026: security hardening
--
-- 1) Student PIN guessing: a wrong PIN raised an exception, which rolled back
--    the failed-attempt counter, so the 5-try lock never happened. Failures
--    now return an error response (HTTP 400, same message) without rolling
--    back, and failures are also limited per network address.
-- 2) A normal admin (operator) could make themselves super admin, grant
--    themselves permissions, or take over accounts by writing the tables
--    directly. Those writes are now refused below super admin.
-- 3) A percent coupon's max discount was applied to each item separately, so
--    a cart of many items could exceed it. It now caps the whole order.
--
-- Safe to run more than once.

begin;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

-- True when the request comes from a server key (Edge Functions).
create or replace function private.alin_request_is_service_role()
returns boolean language sql stable set search_path=pg_catalog as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.role', true), ''),
    nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role',
    ''
  ) = 'service_role'
$$;

-- Client network address as seen by the API gateway, or '' when unknown.
create or replace function private.alin_request_ip()
returns text language plpgsql stable set search_path=pg_catalog as $$
declare v_headers jsonb; v_ip text;
begin
  begin
    v_headers := nullif(current_setting('request.headers', true), '')::jsonb;
  exception when others then
    v_headers := null;
  end;
  if v_headers is null then return ''; end if;
  v_ip := coalesce(
    nullif(btrim(v_headers ->> 'cf-connecting-ip'), ''),
    nullif(btrim(v_headers ->> 'x-real-ip'), ''),
    nullif(btrim(split_part(coalesce(v_headers ->> 'x-forwarded-for', ''), ',', 1)), '')
  );
  return left(coalesce(v_ip, ''), 64);
end $$;

revoke all on function private.alin_request_is_service_role() from public, anon, authenticated;
revoke all on function private.alin_request_ip() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 1) Student login
-- ---------------------------------------------------------------------------

create table if not exists private.student_login_ip_failures(
  ip_hash text primary key,
  window_started_at timestamptz not null default now(),
  failures integer not null default 0
);
revoke all on private.student_login_ip_failures from public, anon, authenticated;

-- 30 wrong tries from one address within an hour block that address for the
-- rest of the hour, whichever phone numbers it tries.
create or replace function private.alin_student_login_ip_blocked(p_ip text)
returns boolean language sql stable security definer set search_path=private,extensions,pg_temp as $$
  select coalesce(p_ip, '') <> '' and exists(
    select 1 from private.student_login_ip_failures f
    where f.ip_hash = encode(extensions.digest(p_ip, 'sha256'), 'hex')
      and f.window_started_at > now() - interval '1 hour'
      and f.failures >= 30
  )
$$;

create or replace function private.alin_student_login_ip_fail(p_ip text)
returns void language plpgsql security definer set search_path=private,extensions,pg_temp as $$
declare v_hash text;
begin
  if coalesce(p_ip, '') = '' then return; end if;
  v_hash := encode(extensions.digest(p_ip, 'sha256'), 'hex');
  insert into private.student_login_ip_failures as f(ip_hash, window_started_at, failures)
  values (v_hash, now(), 1)
  on conflict (ip_hash) do update set
    failures = case when f.window_started_at <= now() - interval '1 hour' then 1 else f.failures + 1 end,
    window_started_at = case when f.window_started_at <= now() - interval '1 hour' then now() else f.window_started_at end;
end $$;

revoke all on function private.alin_student_login_ip_blocked(text) from public, anon, authenticated;
revoke all on function private.alin_student_login_ip_fail(text) from public, anon, authenticated;

-- Same contract as before for apps: success returns {student, token}; a
-- failure is an error with the same Arabic message. The difference is that
-- a wrong PIN is now recorded before answering.
create or replace function public.alin_student_login(p_phone text, p_pin text, p_device text)
returns jsonb language plpgsql security definer set search_path=public,extensions,pg_temp as $$
declare
  v_phone text; v_student public.student_profiles%rowtype; v_account public.student_accounts%rowtype;
  v_token text; v_hash text; v_device_hash text; v_ip text := private.alin_request_ip();
begin
  if private.alin_student_login_ip_blocked(v_ip) then
    raise exception 'تم إيقاف المحاولات مؤقتاً';
  end if;

  v_phone := regexp_replace(translate(btrim(coalesce(p_phone,'')),'٠١٢٣٤٥٦٧٨٩','0123456789'),'[^0-9+]','','g');
  select p.* into v_student from public.student_profiles p where p.phone = v_phone;
  if found then
    select * into v_account from public.student_accounts where student_id = v_student.id for update;
  end if;

  if v_student.id is not null and v_account.student_id is not null
     and v_account.locked_until is not null and v_account.locked_until > now() then
    raise exception 'تم إيقاف المحاولات مؤقتاً';
  end if;

  if v_student.id is null or v_account.student_id is null
     or v_account.pin_hash <> extensions.crypt(coalesce(p_pin,''), v_account.pin_hash) then
    if v_account.student_id is not null then
      -- After 5 wrong tries the account locks for 10 minutes; each further
      -- wrong try locks it again.
      update public.student_accounts
      set failed_attempts = failed_attempts + 1,
          locked_until = case when failed_attempts + 1 >= 5 then now() + interval '10 minutes' else null end
      where student_id = v_student.id;
    end if;
    perform private.alin_student_login_ip_fail(v_ip);
    -- Answer as an error without raising, so the counters above are kept.
    perform set_config('response.status', '400', true);
    return jsonb_build_object(
      'code', 'P0001',
      'message', 'بيانات الدخول غير صحيحة',
      'details', null,
      'hint', null
    );
  end if;

  update public.student_accounts set failed_attempts = 0, locked_until = null where student_id = v_student.id;
  v_token := replace(extensions.gen_random_uuid()::text,'-','')||replace(extensions.gen_random_uuid()::text,'-','');
  v_hash := encode(extensions.digest(v_token,'sha256'),'hex');
  v_device_hash := encode(extensions.digest(coalesce(p_device,''),'sha256'),'hex');
  -- Keep one current session per student/device.
  update public.student_sessions set revoked_at = now()
  where student_id = v_student.id and device_hash = v_device_hash and revoked_at is null;
  insert into public.student_sessions(student_id,token_hash,device_hash,expires_at)
  values (v_student.id, v_hash, v_device_hash, null);
  return jsonb_build_object(
    'student', jsonb_build_object('id',v_student.id,'name',v_student.name,'phone',v_student.phone,'grade',v_student.grade),
    'token', v_token
  );
end $$;

revoke all on function public.alin_student_login(text,text,text) from public;
grant execute on function public.alin_student_login(text,text,text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2) Admin escalation
-- ---------------------------------------------------------------------------

-- Accounts and permissions are created and removed only by the Edge
-- Functions (server key) and the super-admin permission function.
revoke insert, delete, truncate on public.accounts from anon, authenticated;
revoke insert, update, delete, truncate on public.account_permissions from anon, authenticated;

create or replace function public.alin_guard_admin_escalation()
returns trigger language plpgsql security definer set search_path=public,private,pg_temp as $$
declare v_me text;
begin
  -- Direct database sessions (SQL editor, migrations) and server keys are trusted.
  if session_user <> 'authenticator' or private.alin_request_is_service_role() then
    return new;
  end if;
  -- Non-admins are handled by the existing account trigger.
  if not public.alin_is_admin() then
    return new;
  end if;
  v_me := public.alin_current_account_id();
  if exists(
    select 1 from public.accounts a
    where a.id = v_me and a.role = 'admin' and a.admin_level = 'super_admin'
      and a.status = 'active' and a.deleted_at is null
  ) then
    return new;
  end if;

  if new.admin_level is distinct from old.admin_level then
    raise exception 'تغيير مستوى المدير للمدير الأعلى فقط';
  end if;
  if new.auth_user_id is distinct from old.auth_user_id then
    raise exception 'ربط الحساب ببيانات دخول ثانية للمدير الأعلى فقط';
  end if;
  if new.role is distinct from old.role
     and (old.role in ('admin','accountant') or new.role in ('admin','accountant')) then
    raise exception 'تغيير حسابات الإدارة والمحاسبة للمدير الأعلى فقط';
  end if;
  if old.role = 'admin' and old.id is distinct from v_me then
    raise exception 'تعديل حسابات المدراء للمدير الأعلى فقط';
  end if;
  if old.id = v_me and (
    new.status is distinct from old.status or new.deleted_at is distinct from old.deleted_at
  ) then
    raise exception 'ما تگدر تغيّر حالة حسابك بنفسك';
  end if;
  return new;
end $$;

revoke all on function public.alin_guard_admin_escalation() from public, anon, authenticated;

drop trigger if exists accounts_guard_admin_escalation on public.accounts;
create trigger accounts_guard_admin_escalation
before update on public.accounts
for each row execute function public.alin_guard_admin_escalation();

-- ---------------------------------------------------------------------------
-- 3) Percent coupon cap per order
-- ---------------------------------------------------------------------------

-- Patches the live checkout function in place so nothing else in it changes.
do $patch$
declare
  v_oid oid := to_regprocedure('public.alin_create_store_orders_guarded(jsonb,jsonb,jsonb,text,text,text)');
  v_def text;
  v_new text;
begin
  if v_oid is null then
    raise notice 'checkout function not found; coupon cap skipped';
    return;
  end if;
  v_def := pg_get_functiondef(v_oid);
  if v_def like '%v_percent_used%' then
    raise notice 'coupon cap already applied';
    return;
  end if;

  -- The live function may be written a little differently from the repo copy.
  -- If the discount rule is not there, skip this part only (a notice is shown)
  -- so the login and admin protections above still apply.
  if v_def !~* 'v_discount\s*:=\s*least\(\s*v_discount\s*,\s*v_coupon\.max_discount\s*\)\s*;' then
    raise notice 'coupon cap: discount rule not found in the live function; this part was skipped';
    return;
  end if;

  -- add the running total right after DECLARE (first one only)
  v_new := regexp_replace(v_def, '\mdeclare\M', 'declare' || chr(10) || '  v_percent_used numeric := 0;', 'i');
  if v_new = v_def then
    raise notice 'coupon cap: DECLARE section not found; this part was skipped';
    return;
  end if;

  v_new := regexp_replace(
    v_new,
    'v_discount\s*:=\s*least\(\s*v_discount\s*,\s*v_coupon\.max_discount\s*\)\s*;',
    'v_discount:=least(v_discount,greatest(v_coupon.max_discount-v_percent_used,0)); v_percent_used:=v_percent_used+v_discount;',
    'i'
  );

  execute v_new;
end
$patch$;

commit;
