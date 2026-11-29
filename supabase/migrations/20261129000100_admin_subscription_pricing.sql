-- EasyFleet: administrator-controlled subscription pricing (additive).
--
-- Design rules applied here:
--   * Prices live in an append-only history table; subscription_plans.price_inr
--     is legacy metadata only and is NEVER read when creating a new payment.
--   * Money is stored as integer minor units plus an ISO currency code.
--   * Only a server-managed platform pricing roster (or existing server-managed
--     platform_staff SUPPORT_ADMIN) may change prices. Company roles never count.
--   * No existing table, row, policy, grant or function is dropped or rewritten.
--
-- Rollback: supabase/rollback/20261129_admin_pricing_payment_rollback.sql

begin;

-- ---------------------------------------------------------------------------
-- 1. Server-managed pricing admin roster. RLS is on and there are no client
--    write policies. Enrollment is performed by the platform owner (postgres)
--    or by service_role; the Flutter client can never enroll itself.
-- ---------------------------------------------------------------------------
create table if not exists public.platform_pricing_admins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  note text
);

alter table public.platform_pricing_admins enable row level security;

do $do$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'platform_pricing_admins'
      and policyname = 'platform_pricing_admins_select_self'
  ) then
    create policy platform_pricing_admins_select_self on public.platform_pricing_admins
      for select to authenticated using (user_id = (select auth.uid()));
  end if;
end
$do$;

revoke all on public.platform_pricing_admins from public, anon, authenticated;
grant select on public.platform_pricing_admins to authenticated;
grant all on public.platform_pricing_admins to service_role;

-- ---------------------------------------------------------------------------
-- 2. Authorization predicate. SECURITY DEFINER so the roster read cannot be
--    subverted by table RLS; identity comes from auth.uid()/the database role,
--    never from client-controlled metadata. SUPPORT_ADMIN is inherited only
--    from the existing server-managed platform_staff roster.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_is_platform_pricing_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select
    current_setting('role', true) = 'service_role'
    or exists (
      select 1
      from public.platform_pricing_admins pa
      where pa.user_id = (select auth.uid())
    )
    or exists (
      select 1
      from public.platform_staff ps
      where ps.user_id = (select auth.uid())
        and ps.staff_role = 'SUPPORT_ADMIN'
    );
$fn$;

revoke all on function public.easyfleet_is_platform_pricing_admin() from public, anon;
grant execute on function public.easyfleet_is_platform_pricing_admin() to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3. Deterministic UUID helper for migration backfill and webhook event keys.
--    Internal only: no direct client execute privilege.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_subscription_uuid(p_seed text)
returns uuid
language sql
immutable
set search_path = ''
as $fn$
  select (
    substr(md5(p_seed), 1, 8) || '-' ||
    substr(md5(p_seed), 9, 4) || '-' ||
    '4' || substr(md5(p_seed), 14, 3) || '-' ||
    '8' || substr(md5(p_seed), 18, 3) || '-' ||
    substr(md5(p_seed), 21, 12)
  )::uuid;
$fn$;

revoke all on function public.easyfleet_subscription_uuid(text) from public, anon, authenticated;
grant execute on function public.easyfleet_subscription_uuid(text) to service_role;

-- ---------------------------------------------------------------------------
-- 4. Append-only price history. One authoritative price per effective date,
--    at most one future-dated change per plan (immutability means a scheduled
--    change cannot be edited, so a second future change is rejected).
-- ---------------------------------------------------------------------------
create table if not exists public.subscription_price_history (
  id uuid primary key default gen_random_uuid(),
  plan_id text not null references public.subscription_plans (id),
  amount_minor bigint not null
    constraint subscription_price_history_amount_positive check (amount_minor > 0),
  currency text not null
    constraint subscription_price_history_currency_inr check (currency = 'INR'),
  effective_from timestamptz not null,
  previous_amount_minor bigint
    check (previous_amount_minor is null or previous_amount_minor > 0),
  changed_by uuid references auth.users (id),
  changed_at timestamptz not null default now(),
  note text,
  idempotency_key uuid not null
    constraint subscription_price_history_idempotency_key_key unique,
  constraint subscription_price_history_plan_effective_key unique (plan_id, effective_from)
);

create index if not exists subscription_price_history_plan_effective_idx
  on public.subscription_price_history (plan_id, effective_from desc, changed_at desc, id desc);

do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'subscription_price_history_amount_positive') then
    alter table public.subscription_price_history
      add constraint subscription_price_history_amount_positive check (amount_minor > 0);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'subscription_price_history_currency_inr') then
    alter table public.subscription_price_history
      add constraint subscription_price_history_currency_inr check (currency = 'INR');
  end if;
  if not exists (select 1 from pg_constraint where conname = 'subscription_price_history_idempotency_key_key') then
    alter table public.subscription_price_history
      add constraint subscription_price_history_idempotency_key_key unique (idempotency_key);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'subscription_price_history_plan_effective_key') then
    alter table public.subscription_price_history
      add constraint subscription_price_history_plan_effective_key unique (plan_id, effective_from);
  end if;
end
$do$;

alter table public.subscription_price_history enable row level security;

do $do$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'subscription_price_history'
      and policyname = 'subscription_price_history_admin_select'
  ) then
    create policy subscription_price_history_admin_select on public.subscription_price_history
      for select to authenticated using (public.easyfleet_is_platform_pricing_admin());
  end if;
end
$do$;

revoke all on public.subscription_price_history from public, anon, authenticated;
grant select on public.subscription_price_history to authenticated;
grant all on public.subscription_price_history to service_role;

create or replace function public.easyfleet_prevent_subscription_price_mutation()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  raise exception 'Subscription price history is append-only and cannot be modified or deleted.';
end;
$fn$;

revoke all on function public.easyfleet_prevent_subscription_price_mutation() from public, anon, authenticated;
grant execute on function public.easyfleet_prevent_subscription_price_mutation() to service_role;

do $do$
begin
  if not exists (select 1 from pg_trigger where tgname = 'subscription_price_history_immutable') then
    create trigger subscription_price_history_immutable
      before update or delete on public.subscription_price_history
      for each row execute function public.easyfleet_prevent_subscription_price_mutation();
  end if;
end
$do$;

-- ---------------------------------------------------------------------------
-- 5. Safe one-time backfill from legacy plan metadata. Only INR plans are
--    seeded; a non-INR plan fails closed until an admin configures a price.
-- ---------------------------------------------------------------------------
do $do$
declare
  v_plan record;
begin
  for v_plan in
    select id, price_inr, currency, created_at
    from public.subscription_plans
    where upper(btrim(coalesce(currency, 'INR'))) = 'INR'
  loop
    insert into public.subscription_price_history (
      id, plan_id, amount_minor, currency, effective_from,
      previous_amount_minor, changed_by, changed_at, note, idempotency_key
    )
    values (
      public.easyfleet_subscription_uuid('easyfleet-price-backfill-v1:' || v_plan.id),
      v_plan.id,
      round(v_plan.price_inr * 100)::bigint,
      'INR',
      coalesce(v_plan.created_at, now()),
      null,
      null,
      now(),
      'Backfill from legacy subscription_plans.price_inr',
      public.easyfleet_subscription_uuid('easyfleet-price-backfill-key-v1:' || v_plan.id)
    )
    where not exists (
      select 1 from public.subscription_price_history h where h.plan_id = v_plan.id
    )
      and round(v_plan.price_inr * 100)::bigint > 0;
  end loop;
end
$do$;

-- ---------------------------------------------------------------------------
-- 6. Single price resolver: current row + next scheduled row, derived only
--    from history. Plan name/duration still come from subscription_plans.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_resolve_subscription_price(p_plan_id text)
returns table (
  plan_id text,
  plan_name text,
  currency text,
  amount_minor bigint,
  effective_from timestamptz,
  duration_days integer,
  price_change_id uuid,
  next_amount_minor bigint,
  next_currency text,
  next_effective_from timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_plan public.subscription_plans%rowtype;
  v_current public.subscription_price_history%rowtype;
  v_next public.subscription_price_history%rowtype;
begin
  if p_plan_id is null or btrim(p_plan_id) = '' then
    raise exception 'PLAN_ID_REQUIRED';
  end if;

  select * into v_plan
  from public.subscription_plans
  where id = p_plan_id and is_active;
  if not found then
    raise exception 'UNKNOWN_SUBSCRIPTION_PLAN';
  end if;

  select * into v_current
  from public.subscription_price_history h
  where h.plan_id = p_plan_id
    and h.effective_from <= now()
  order by h.effective_from desc, h.changed_at desc, h.id desc
  limit 1;
  if not found then
    raise exception 'NO_ACTIVE_SUBSCRIPTION_PRICING';
  end if;

  select * into v_next
  from public.subscription_price_history h
  where h.plan_id = p_plan_id
    and h.effective_from > now()
  order by h.effective_from asc, h.changed_at asc, h.id asc
  limit 1;

  return query
  select
    p_plan_id,
    v_plan.name,
    v_current.currency,
    v_current.amount_minor,
    v_current.effective_from,
    v_plan.duration_days,
    v_current.id,
    v_next.amount_minor,
    v_next.currency,
    v_next.effective_from;
end;
$fn$;

revoke all on function public.easyfleet_resolve_subscription_price(text) from public, anon, authenticated;
grant execute on function public.easyfleet_resolve_subscription_price(text) to service_role;

-- ---------------------------------------------------------------------------
-- 7. Client-facing price reader (Flutter contract). amount is a display string
--    derived from integer minor units (INR exponent = 2).
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_get_subscription_pricing(
  p_plan_id text default 'TRANSPORTER_MONTHLY'
)
returns table (
  plan_id text,
  plan_name text,
  currency text,
  amount_minor bigint,
  amount text,
  effective_from timestamptz,
  duration_days integer,
  next_amount_minor bigint,
  next_currency text,
  next_effective_from timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  return query
  select
    r.plan_id,
    r.plan_name,
    r.currency,
    r.amount_minor,
    to_char(r.amount_minor::numeric / 100, 'FM9999999999999990.00'),
    r.effective_from,
    r.duration_days,
    r.next_amount_minor,
    r.next_currency,
    r.next_effective_from
  from public.easyfleet_resolve_subscription_price(p_plan_id) r;
end;
$fn$;

revoke all on function public.easyfleet_get_subscription_pricing(text) from public, anon;
grant execute on function public.easyfleet_get_subscription_pricing(text) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 8. Admin/service-only price change. Idempotent, serialized, append-only.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_set_subscription_pricing(
  p_plan_id text,
  p_amount_minor bigint,
  p_currency text,
  p_effective_from timestamptz,
  p_idempotency_key uuid,
  p_note text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_currency text;
  v_existing public.subscription_price_history%rowtype;
  v_previous bigint;
  v_id uuid;
begin
  if not public.easyfleet_is_platform_pricing_admin() then
    raise exception 'PRICING_ADMIN_REQUIRED';
  end if;
  if p_plan_id is null or btrim(p_plan_id) = '' then
    raise exception 'PLAN_ID_REQUIRED';
  end if;
  if p_idempotency_key is null then
    raise exception 'IDEMPOTENCY_KEY_REQUIRED';
  end if;

  v_currency := upper(btrim(coalesce(p_currency, '')));

  perform pg_advisory_xact_lock(hashtextextended('subscription-pricing:' || p_plan_id, 0));

  -- Replay first: an identical request always returns the original history id.
  select * into v_existing
  from public.subscription_price_history
  where idempotency_key = p_idempotency_key;
  if found then
    if v_existing.plan_id <> p_plan_id
       or v_existing.amount_minor <> p_amount_minor
       or v_existing.currency <> v_currency
       or v_existing.effective_from is distinct from p_effective_from then
      raise exception 'PRICING_IDEMPOTENCY_KEY_CONFLICT' using errcode = '23505';
    end if;
    return v_existing.id;
  end if;

  if p_amount_minor is null or p_amount_minor <= 0 then
    raise exception 'AMOUNT_MINOR_MUST_BE_POSITIVE';
  end if;
  if v_currency <> 'INR' then
    raise exception 'UNSUPPORTED_CURRENCY: only INR is supported';
  end if;
  if p_effective_from is null then
    raise exception 'EFFECTIVE_FROM_REQUIRED';
  end if;
  if not exists (
    select 1 from public.subscription_plans where id = p_plan_id and is_active
  ) then
    raise exception 'UNKNOWN_SUBSCRIPTION_PLAN';
  end if;

  if p_effective_from > now() and exists (
    select 1
    from public.subscription_price_history h
    where h.plan_id = p_plan_id and h.effective_from > now()
  ) then
    raise exception 'FUTURE_PRICE_CHANGE_ALREADY_SCHEDULED';
  end if;

  select h.amount_minor into v_previous
  from public.subscription_price_history h
  where h.plan_id = p_plan_id
    and h.effective_from < p_effective_from
  order by h.effective_from desc, h.changed_at desc, h.id desc
  limit 1;

  insert into public.subscription_price_history (
    plan_id, amount_minor, currency, effective_from,
    previous_amount_minor, changed_by, changed_at, note, idempotency_key
  )
  values (
    p_plan_id, p_amount_minor, v_currency, p_effective_from,
    v_previous, (select auth.uid()), now(), nullif(btrim(coalesce(p_note, '')), ''),
    p_idempotency_key
  )
  returning id into v_id;

  return v_id;
end;
$fn$;

revoke all on function public.easyfleet_set_subscription_pricing(text, bigint, text, timestamptz, uuid, text) from public, anon;
grant execute on function public.easyfleet_set_subscription_pricing(text, bigint, text, timestamptz, uuid, text) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 9. Admin/service-only history listing.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_list_subscription_pricing_history(
  p_plan_id text default 'TRANSPORTER_MONTHLY',
  p_limit integer default 50
)
returns table (
  id uuid,
  plan_id text,
  amount_minor bigint,
  currency text,
  effective_from timestamptz,
  previous_amount_minor bigint,
  changed_by uuid,
  changed_at timestamptz,
  note text
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not public.easyfleet_is_platform_pricing_admin() then
    raise exception 'PRICING_ADMIN_REQUIRED';
  end if;

  return query
  select h.id, h.plan_id, h.amount_minor, h.currency, h.effective_from,
         h.previous_amount_minor, h.changed_by, h.changed_at, h.note
  from public.subscription_price_history h
  where p_plan_id is null or h.plan_id = p_plan_id
  order by h.effective_from desc, h.changed_at desc, h.id desc
  limit least(greatest(coalesce(p_limit, 50), 1), 200);
end;
$fn$;

revoke all on function public.easyfleet_list_subscription_pricing_history(text, integer) from public, anon;
grant execute on function public.easyfleet_list_subscription_pricing_history(text, integer) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 10. Additive immutable snapshot columns on payment_transactions. Existing
--     rows are backfilled from amount_inr/currency; no row is deleted or
--     otherwise altered beyond this additive backfill.
-- ---------------------------------------------------------------------------
alter table public.payment_transactions add column if not exists amount_minor bigint;
alter table public.payment_transactions add column if not exists price_currency text;
alter table public.payment_transactions add column if not exists price_effective_from timestamptz;
alter table public.payment_transactions add column if not exists price_change_id uuid;
alter table public.payment_transactions add column if not exists pricing_snapshot jsonb;

update public.payment_transactions
set amount_minor = coalesce(amount_minor, round(amount_inr * 100)::bigint),
    price_currency = coalesce(price_currency, upper(btrim(coalesce(currency, 'INR')))),
    price_effective_from = coalesce(price_effective_from, created_at),
    pricing_snapshot = coalesce(pricing_snapshot, jsonb_build_object(
      'source', 'LEGACY_BACKFILL',
      'amount_inr', amount_inr,
      'amount_minor', round(amount_inr * 100)::bigint,
      'currency', coalesce(currency, 'INR'),
      'effective_from', created_at,
      'plan_id', case
        when purpose in ('SUBSCRIPTION', 'RENEWAL') then 'TRANSPORTER_MONTHLY'
        else null
      end
    ))
where amount_minor is null
   or price_currency is null
   or price_effective_from is null
   or pricing_snapshot is null;

do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'payment_transactions_amount_minor_nonnegative') then
    alter table public.payment_transactions
      add constraint payment_transactions_amount_minor_nonnegative
      check (amount_minor is null or amount_minor >= 0);
  end if;
  -- Intentionally no table-level currency check here: legacy rows may carry
  -- non-INR metadata. New-flow RPCs validate INR explicitly before writing.
  if not exists (select 1 from pg_constraint where conname = 'payment_transactions_price_change_fkey') then
    alter table public.payment_transactions
      add constraint payment_transactions_price_change_fkey
      foreign key (price_change_id) references public.subscription_price_history (id);
  end if;
end
$do$;

create or replace function public.easyfleet_protect_payment_price_snapshot()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if new.amount_minor is distinct from old.amount_minor
     or new.price_currency is distinct from old.price_currency
     or new.price_effective_from is distinct from old.price_effective_from
     or new.price_change_id is distinct from old.price_change_id
     or new.pricing_snapshot is distinct from old.pricing_snapshot then
    raise exception 'PAYMENT_PRICE_SNAPSHOT_IMMUTABLE';
  end if;
  return new;
end;
$fn$;

revoke all on function public.easyfleet_protect_payment_price_snapshot() from public, anon, authenticated;
grant execute on function public.easyfleet_protect_payment_price_snapshot() to service_role;

do $do$
begin
  if not exists (select 1 from pg_trigger where tgname = 'payment_transactions_price_snapshot_immutable') then
    create trigger payment_transactions_price_snapshot_immutable
      before update on public.payment_transactions
      for each row execute function public.easyfleet_protect_payment_price_snapshot();
  end if;
end
$do$;

create index if not exists payment_transactions_status_created_idx
  on public.payment_transactions (status, created_at desc);
create index if not exists payment_transactions_company_status_created_idx
  on public.payment_transactions (company_id, status, created_at desc);

-- Additive read path only; existing company-member select policy is untouched.
do $do$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'payment_transactions'
      and policyname = 'payment_transactions_pricing_admin_select'
  ) then
    create policy payment_transactions_pricing_admin_select on public.payment_transactions
      for select to authenticated using (public.easyfleet_is_platform_pricing_admin());
  end if;
end
$do$;

notify pgrst, 'reload schema';

commit;
