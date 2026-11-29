-- EasyFleet: administrator-controlled subscription payment capture (additive).
--
-- Money path: the company OWNER/ADMIN creates a PENDING request; the price is
-- snapshotted from the immutable pricing history. A platform pricing admin
-- (or a verified Razorpay webhook through service_role) captures against that
-- snapshot exactly once, and only the first capture extends the subscription.
--
-- No existing function is dropped. The old client-callable activation RPC is
-- kept for rollback/service use but its authenticated/anon execute is revoked.
--
-- Rollback: supabase/rollback/20261129_admin_pricing_payment_rollback.sql

begin;

-- ---------------------------------------------------------------------------
-- 1. Durable capture ledger: one row per payment, unique payment_id enforces
--    "captured exactly once". Replays are answered from this table.
-- ---------------------------------------------------------------------------
create table if not exists public.subscription_payment_captures (
  id uuid primary key default gen_random_uuid(),
  payment_id uuid not null unique references public.payment_transactions (id),
  company_id uuid not null references public.companies (id),
  subscription_id uuid not null references public.company_subscriptions (id),
  amount_minor bigint not null check (amount_minor > 0),
  currency text not null check (currency = 'INR'),
  provider_reference text not null,
  source text not null check (source in ('ADMIN_APPROVAL', 'WEBHOOK')),
  idempotency_key uuid not null unique,
  captured_by uuid references auth.users (id),
  captured_at timestamptz not null default now(),
  notes text
);

create index if not exists subscription_payment_captures_company_captured_idx
  on public.subscription_payment_captures (company_id, captured_at desc);

alter table public.subscription_payment_captures enable row level security;

do $do$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'subscription_payment_captures'
      and policyname = 'subscription_payment_captures_admin_select'
  ) then
    create policy subscription_payment_captures_admin_select on public.subscription_payment_captures
      for select to authenticated using (public.easyfleet_is_platform_pricing_admin());
  end if;
end
$do$;

revoke all on public.subscription_payment_captures from public, anon, authenticated;
grant select on public.subscription_payment_captures to authenticated;
grant all on public.subscription_payment_captures to service_role;

-- ---------------------------------------------------------------------------
-- 2. Durable webhook event inbox. event_id is unique; a verified event is
--    accepted only after the capture RPC returns successfully.
-- ---------------------------------------------------------------------------
create table if not exists public.subscription_payment_webhook_events (
  id uuid primary key default gen_random_uuid(),
  event_id text not null unique,
  payment_id uuid not null references public.payment_transactions (id),
  company_id uuid not null references public.companies (id),
  amount_minor bigint not null check (amount_minor > 0),
  currency text not null check (currency = 'INR'),
  provider_reference text not null,
  payload_hash text not null check (payload_hash ~ '^[0-9a-f]{64}$'),
  idempotency_key uuid not null unique,
  -- FAILED is reserved for service-role failure records; a successful capture
  -- path only ever writes PENDING -> PROCESSED.
  status text not null default 'PENDING'
    check (status in ('PENDING', 'PROCESSED', 'FAILED')),
  attempts integer not null default 0 check (attempts >= 0),
  received_at timestamptz not null default now(),
  processed_at timestamptz
);

create index if not exists subscription_payment_webhook_events_status_received_idx
  on public.subscription_payment_webhook_events (status, received_at desc);

do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'subscription_payment_captures_payment_id_key') then
    alter table public.subscription_payment_captures
      add constraint subscription_payment_captures_payment_id_key unique (payment_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'subscription_payment_captures_idempotency_key_key') then
    alter table public.subscription_payment_captures
      add constraint subscription_payment_captures_idempotency_key_key unique (idempotency_key);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'subscription_payment_webhook_events_event_id_key') then
    alter table public.subscription_payment_webhook_events
      add constraint subscription_payment_webhook_events_event_id_key unique (event_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'subscription_payment_webhook_events_idempotency_key_key') then
    alter table public.subscription_payment_webhook_events
      add constraint subscription_payment_webhook_events_idempotency_key_key unique (idempotency_key);
  end if;
end
$do$;

alter table public.subscription_payment_webhook_events enable row level security;

do $do$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'subscription_payment_webhook_events'
      and policyname = 'subscription_payment_webhook_events_admin_select'
  ) then
    create policy subscription_payment_webhook_events_admin_select on public.subscription_payment_webhook_events
      for select to authenticated using (public.easyfleet_is_platform_pricing_admin());
  end if;
end
$do$;

revoke all on public.subscription_payment_webhook_events from public, anon, authenticated;
grant select on public.subscription_payment_webhook_events to authenticated;
grant all on public.subscription_payment_webhook_events to service_role;

-- ---------------------------------------------------------------------------
-- 3. Shared capture logic. Internal only; both the admin RPC and the
--    service-role webhook RPC call it so there is a single state machine:
--    PENDING -> CAPTURED, with subscription extension on the first transition.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_capture_subscription_payment(
  p_payment_id uuid,
  p_provider_reference text,
  p_expected_amount_minor bigint,
  p_currency text,
  p_idempotency_key uuid,
  p_notes text default null,
  p_captured_by uuid default null,
  p_source text default 'ADMIN_APPROVAL'
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_payment public.payment_transactions%rowtype;
  v_capture public.subscription_payment_captures%rowtype;
  v_subscription public.company_subscriptions%rowtype;
  v_snapshot jsonb;
  v_plan_id text;
  v_duration integer;
  v_base timestamptz;
  v_reference text;
  v_currency text;
  v_subscription_id uuid;
begin
  if p_payment_id is null or p_idempotency_key is null then
    raise exception 'PAYMENT_AND_IDEMPOTENCY_KEY_REQUIRED';
  end if;

  v_reference := nullif(btrim(coalesce(p_provider_reference, '')), '');
  if v_reference is null then
    raise exception 'PROVIDER_REFERENCE_REQUIRED';
  end if;

  v_currency := upper(btrim(coalesce(p_currency, '')));
  if v_currency <> 'INR' then
    raise exception 'UNSUPPORTED_CURRENCY';
  end if;
  if p_expected_amount_minor is null or p_expected_amount_minor <= 0 then
    raise exception 'AMOUNT_MINOR_MUST_BE_POSITIVE';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('subscription-payment-capture:' || p_payment_id::text, 0));

  -- Durable replay: never re-capture or re-extend.
  select * into v_capture
  from public.subscription_payment_captures
  where payment_id = p_payment_id;
  if found then
    if v_capture.idempotency_key <> p_idempotency_key
       or v_capture.amount_minor <> p_expected_amount_minor
       or v_capture.currency <> v_currency
       or v_capture.provider_reference <> v_reference then
      raise exception 'CAPTURE_MISMATCH' using errcode = '23505';
    end if;
    return v_capture.subscription_id;
  end if;

  select * into v_payment
  from public.payment_transactions
  where id = p_payment_id
  for update;
  if not found then
    raise exception 'PAYMENT_NOT_FOUND';
  end if;
  if v_payment.status <> 'PENDING' then
    if v_payment.status = 'CAPTURED' then
      raise exception 'PAYMENT_ALREADY_CAPTURED_WITHOUT_CAPTURE_RECORD';
    end if;
    raise exception 'PAYMENT_NOT_CAPTURABLE: %', v_payment.status;
  end if;
  if v_payment.purpose not in ('SUBSCRIPTION', 'RENEWAL') then
    raise exception 'NOT_A_SUBSCRIPTION_PAYMENT';
  end if;
  if coalesce(v_payment.amount_minor, -1) <> p_expected_amount_minor then
    raise exception 'AMOUNT_MISMATCH';
  end if;
  if coalesce(v_payment.price_currency, '') <> v_currency then
    raise exception 'CURRENCY_MISMATCH';
  end if;
  if v_payment.provider_reference is not null
     and v_payment.provider_reference <> v_reference then
    raise exception 'PROVIDER_REFERENCE_MISMATCH';
  end if;
  if not exists (select 1 from public.companies where id = v_payment.company_id) then
    raise exception 'COMPANY_NOT_FOUND';
  end if;

  v_snapshot := coalesce(v_payment.pricing_snapshot, '{}'::jsonb);
  v_plan_id := nullif(v_snapshot ->> 'plan_id', '');
  if v_plan_id is null then
    raise exception 'PAYMENT_SNAPSHOT_MISSING_PLAN';
  end if;
  select duration_days into v_duration
  from public.subscription_plans
  where id = v_plan_id;
  if v_duration is null then
    raise exception 'UNKNOWN_SUBSCRIPTION_PLAN';
  end if;

  -- Exactly-once capture: the guarded update is the state-machine transition.
  update public.payment_transactions
  set status = 'CAPTURED',
      provider_reference = coalesce(provider_reference, v_reference),
      notes = case
        when nullif(btrim(coalesce(p_notes, '')), '') is null then notes
        else nullif(btrim(p_notes), '')
      end
  where id = p_payment_id
    and status = 'PENDING';
  if not found then
    raise exception 'PAYMENT_CAPTURE_RACE';
  end if;

  -- Preserve every paid period: start the new one after max(now(), valid_until).
  select * into v_subscription
  from public.company_subscriptions
  where company_id = v_payment.company_id
  for update;

  v_base := greatest(now(), coalesce(v_subscription.valid_until, now()));

  if v_subscription.id is null then
    insert into public.company_subscriptions (company_id, plan_id, status, started_at, valid_until)
    values (
      v_payment.company_id, v_plan_id, 'ACTIVE', now(),
      v_base + make_interval(days => v_duration)
    )
    returning id into v_subscription_id;
  else
    update public.company_subscriptions
    set plan_id = v_plan_id,
        status = 'ACTIVE',
        cancelled_at = null,
        valid_until = v_base + make_interval(days => v_duration),
        updated_at = now()
    where id = v_subscription.id
    returning id into v_subscription_id;
  end if;

  -- Link the captured payment to the period it purchased. This preserves the
  -- existing reporting/RENEWAL classification convention and touches no
  -- immutable snapshot column.
  update public.payment_transactions
  set subscription_id = v_subscription_id
  where id = p_payment_id;

  insert into public.subscription_payment_captures (
    payment_id, company_id, subscription_id, amount_minor, currency,
    provider_reference, source, idempotency_key, captured_by, captured_at, notes
  ) values (
    p_payment_id, v_payment.company_id, v_subscription_id, p_expected_amount_minor,
    v_currency, v_reference, p_source, p_idempotency_key, p_captured_by, now(),
    nullif(btrim(coalesce(p_notes, '')), '')
  );

  perform public.easyfleet_write_audit_event(
    v_payment.company_id,
    'PAYMENT',
    p_payment_id,
    'SUBSCRIPTION_PAYMENT_CAPTURED',
    public.easyfleet_subscription_uuid('audit-capture:' || p_idempotency_key::text),
    jsonb_build_object(
      'payment_id', p_payment_id,
      'subscription_id', v_subscription_id,
      'amount_minor', p_expected_amount_minor,
      'currency', v_currency,
      'provider_reference', v_reference,
      'source', p_source,
      'valid_until', (select valid_until from public.company_subscriptions where id = v_subscription_id)
    )
  );

  return v_subscription_id;
end;
$fn$;

revoke all on function public.easyfleet_capture_subscription_payment(uuid, text, bigint, text, uuid, text, uuid, text)
  from public, anon, authenticated;
grant execute on function public.easyfleet_capture_subscription_payment(uuid, text, bigint, text, uuid, text, uuid, text)
  to service_role;

-- ---------------------------------------------------------------------------
-- 4. Company RPC: create a PENDING request with an authoritative price
--    snapshot. No amount parameter exists and no subscription is touched.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_request_subscription_payment(
  p_company_id uuid,
  p_plan_id text,
  p_method text,
  p_provider_reference text default null,
  p_notes text default null,
  -- PostgreSQL requires trailing parameters to have defaults; callers must
  -- still supply a non-null key (validated below). Function identity is
  -- (uuid, text, text, text, text, uuid) as agreed with the Flutter team.
  p_idempotency_key uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_existing public.payment_transactions%rowtype;
  v_price record;
  v_purpose text;
  v_payment_id uuid;
  v_snapshot jsonb;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;
  if p_company_id is null or p_plan_id is null or p_idempotency_key is null then
    raise exception 'COMPANY_PLAN_AND_IDEMPOTENCY_KEY_REQUIRED';
  end if;
  if p_method not in ('MANUAL', 'UPI', 'RAZORPAY', 'OTHER') then
    raise exception 'Invalid payment method';
  end if;
  if not public.is_company_manager(p_company_id) then
    raise exception 'Active OWNER or ADMIN company membership required';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('subscription-payment-request:' || p_company_id::text, 0));

  select * into v_existing
  from public.payment_transactions
  where idempotency_key = p_idempotency_key
  for update;
  if found then
    if v_existing.company_id <> p_company_id
       or coalesce(v_existing.pricing_snapshot ->> 'plan_id', '') <> p_plan_id
       or v_existing.method <> p_method then
      raise exception 'PAYMENT_IDEMPOTENCY_KEY_CONFLICT' using errcode = '23505';
    end if;
    -- Replay returns the original id and performs no side effects.
    return v_existing.id;
  end if;

  select * into v_price from public.easyfleet_resolve_subscription_price(p_plan_id);

  v_purpose := case
    when exists (
      select 1 from public.payment_transactions
      where company_id = p_company_id
        and status = 'CAPTURED'
        and subscription_id is not null
        and purpose in ('SUBSCRIPTION', 'RENEWAL')
    ) then 'RENEWAL'
    else 'SUBSCRIPTION'
  end;

  v_snapshot := jsonb_build_object(
    'source', 'PRICING_HISTORY',
    'plan_id', v_price.plan_id,
    'plan_name', v_price.plan_name,
    'amount_minor', v_price.amount_minor,
    'currency', v_price.currency,
    'price_effective_from', v_price.effective_from,
    'price_change_id', v_price.price_change_id,
    'duration_days', v_price.duration_days,
    'next_amount_minor', v_price.next_amount_minor,
    'next_currency', v_price.next_currency,
    'next_effective_from', v_price.next_effective_from,
    'purpose', v_purpose,
    'requested_at', now()
  );

  insert into public.payment_transactions (
    company_id, subscription_id, purpose, amount_inr, currency, method,
    provider_reference, status, notes, recorded_by, idempotency_key,
    amount_minor, price_currency, price_effective_from, price_change_id,
    pricing_snapshot
  )
  values (
    p_company_id, null, v_purpose, v_price.amount_minor::numeric / 100,
    v_price.currency, p_method,
    nullif(btrim(coalesce(p_provider_reference, '')), ''),
    'PENDING', nullif(btrim(coalesce(p_notes, '')), ''),
    (select auth.uid()), p_idempotency_key,
    v_price.amount_minor, v_price.currency, v_price.effective_from,
    v_price.price_change_id, v_snapshot
  )
  returning id into v_payment_id;

  perform public.easyfleet_write_audit_event(
    p_company_id,
    'PAYMENT',
    v_payment_id,
    'SUBSCRIPTION_PAYMENT_REQUESTED',
    p_idempotency_key,
    v_snapshot
  );

  return v_payment_id;
end;
$fn$;

revoke all on function public.easyfleet_request_subscription_payment(uuid, text, text, text, text, uuid) from public, anon;
grant execute on function public.easyfleet_request_subscription_payment(uuid, text, text, text, text, uuid) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 5. Office/admin approval. Admin status is checked in the database, not in
--    client-supplied metadata. Amounts are checked against the stored snapshot.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_approve_subscription_payment(
  p_payment_id uuid,
  p_provider_reference text,
  p_expected_amount_minor bigint,
  p_currency text,
  p_idempotency_key uuid,
  p_notes text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not public.easyfleet_is_platform_pricing_admin() then
    raise exception 'PRICING_ADMIN_REQUIRED';
  end if;

  return public.easyfleet_capture_subscription_payment(
    p_payment_id,
    p_provider_reference,
    p_expected_amount_minor,
    p_currency,
    p_idempotency_key,
    p_notes,
    (select auth.uid()),
    'ADMIN_APPROVAL'
  );
end;
$fn$;

revoke all on function public.easyfleet_approve_subscription_payment(uuid, text, bigint, text, uuid, text) from public, anon;
grant execute on function public.easyfleet_approve_subscription_payment(uuid, text, bigint, text, uuid, text) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 6. Webhook capture. Service role only. The event inbox is durable and the
--    event id is the dedupe key; a replay returns the same subscription id.
--    If an admin already captured the payment, a verified webhook converges
--    on the same capture instead of extending a second period.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_capture_subscription_payment_webhook(
  p_event_id text,
  p_payment_id uuid,
  p_amount_minor bigint,
  p_currency text,
  p_company_id uuid,
  p_provider_reference text,
  p_payload_hash text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_event public.subscription_payment_webhook_events%rowtype;
  v_payment public.payment_transactions%rowtype;
  v_capture public.subscription_payment_captures%rowtype;
  v_reference text;
  v_currency text;
  v_subscription_id uuid;
  v_inbox_id uuid;
begin
  if current_setting('role', true) <> 'service_role' then
    raise exception 'SERVICE_ROLE_REQUIRED';
  end if;
  if p_event_id is null or btrim(p_event_id) = '' or length(p_event_id) > 128 then
    raise exception 'WEBHOOK_EVENT_ID_REQUIRED';
  end if;
  if p_payment_id is null or p_company_id is null then
    raise exception 'WEBHOOK_IDENTITY_REQUIRED';
  end if;
  if p_amount_minor is null or p_amount_minor <= 0 then
    raise exception 'AMOUNT_MINOR_MUST_BE_POSITIVE';
  end if;
  if p_payload_hash is null or p_payload_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'PAYLOAD_HASH_INVALID';
  end if;

  v_reference := nullif(btrim(coalesce(p_provider_reference, '')), '');
  if v_reference is null then
    raise exception 'PROVIDER_REFERENCE_REQUIRED';
  end if;
  v_currency := upper(btrim(coalesce(p_currency, '')));
  if v_currency <> 'INR' then
    raise exception 'UNSUPPORTED_CURRENCY';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('subscription-payment-webhook:' || p_event_id, 0)
  );

  select * into v_event
  from public.subscription_payment_webhook_events
  where event_id = p_event_id
  for update;

  if not found then
    insert into public.subscription_payment_webhook_events (
      event_id, payment_id, company_id, amount_minor, currency,
      provider_reference, payload_hash, idempotency_key, status, attempts
    )
    values (
      btrim(p_event_id), p_payment_id, p_company_id, p_amount_minor, v_currency,
      v_reference, p_payload_hash,
      public.easyfleet_subscription_uuid('easyfleet-webhook:' || btrim(p_event_id)),
      'PENDING', 0
    )
    returning id into v_inbox_id;

    select * into v_event
    from public.subscription_payment_webhook_events
    where id = v_inbox_id;
  end if;

  -- An event id is immutable: a replay with different contents is an attack
  -- or a processor bug, never a reason to overwrite stored evidence.
  if v_event.payment_id <> p_payment_id
     or v_event.company_id <> p_company_id
     or v_event.amount_minor <> p_amount_minor
     or v_event.currency <> v_currency
     or v_event.provider_reference <> v_reference
     or v_event.payload_hash <> p_payload_hash then
    raise exception 'WEBHOOK_EVENT_MISMATCH' using errcode = '23505';
  end if;

  select * into v_payment
  from public.payment_transactions
  where id = p_payment_id;
  if not found then
    raise exception 'PAYMENT_NOT_FOUND';
  end if;
  if v_payment.company_id <> p_company_id then
    raise exception 'COMPANY_MISMATCH';
  end if;
  if v_payment.status not in ('PENDING', 'CAPTURED') then
    raise exception 'PAYMENT_NOT_CAPTURABLE: %', v_payment.status;
  end if;

  -- Converge with admin approval: one payment has exactly one capture row.
  select * into v_capture
  from public.subscription_payment_captures
  where payment_id = p_payment_id;
  if found then
    if v_capture.company_id <> p_company_id
       or v_capture.amount_minor <> p_amount_minor
       or v_capture.currency <> v_currency
       or v_capture.provider_reference <> v_reference then
      raise exception 'CAPTURE_MISMATCH' using errcode = '23505';
    end if;
    update public.subscription_payment_webhook_events
    set status = 'PROCESSED', processed_at = coalesce(processed_at, now()),
        attempts = attempts + 1
    where id = v_event.id;
    return v_capture.subscription_id;
  end if;

  if v_event.status = 'PROCESSED' then
    raise exception 'PROCESSED_EVENT_WITHOUT_CAPTURE';
  end if;

  -- Single capture path, keyed by the event id: duplicates replay safely.
  v_subscription_id := public.easyfleet_capture_subscription_payment(
    p_payment_id,
    v_reference,
    p_amount_minor,
    v_currency,
    v_event.idempotency_key,
    'Razorpay webhook event ' || btrim(p_event_id),
    null,
    'WEBHOOK'
  );

  update public.subscription_payment_webhook_events
  set status = 'PROCESSED', processed_at = now(), attempts = attempts + 1
  where id = v_event.id;

  return v_subscription_id;
end;
$fn$;

revoke all on function public.easyfleet_capture_subscription_payment_webhook(text, uuid, bigint, text, uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.easyfleet_capture_subscription_payment_webhook(text, uuid, bigint, text, uuid, text, text)
  to service_role;

-- ---------------------------------------------------------------------------
-- 7. Cross-company admin payment list (SECURITY DEFINER read path only).
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_list_admin_payments(
  p_status text default null,
  p_limit integer default 50
)
returns table (
  id uuid,
  company_id uuid,
  company_name text,
  plan_id text,
  purpose text,
  amount_minor bigint,
  currency text,
  method text,
  provider_reference text,
  status text,
  created_at timestamptz,
  recorded_by uuid
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_status text;
begin
  if not public.easyfleet_is_platform_pricing_admin() then
    raise exception 'PRICING_ADMIN_REQUIRED';
  end if;

  v_status := nullif(btrim(coalesce(p_status, '')), '');
  if v_status is not null then
    v_status := upper(v_status);
    if v_status not in ('PENDING', 'CAPTURED', 'FAILED', 'REFUNDED') then
      raise exception 'UNKNOWN_PAYMENT_STATUS';
    end if;
  end if;

  return query
  select
    pt.id,
    pt.company_id,
    c.name,
    coalesce(nullif(pt.pricing_snapshot ->> 'plan_id', ''), 'TRANSPORTER_MONTHLY'),
    pt.purpose,
    coalesce(pt.amount_minor, round(pt.amount_inr * 100)::bigint),
    coalesce(pt.price_currency, upper(btrim(coalesce(pt.currency, 'INR')))),
    pt.method,
    pt.provider_reference,
    pt.status,
    pt.created_at,
    pt.recorded_by
  from public.payment_transactions pt
  join public.companies c on c.id = pt.company_id
  where v_status is null or pt.status = v_status
  order by pt.created_at desc, pt.id desc
  limit least(greatest(coalesce(p_limit, 50), 1), 200);
end;
$fn$;

revoke all on function public.easyfleet_list_admin_payments(text, integer) from public, anon;
grant execute on function public.easyfleet_list_admin_payments(text, integer) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 8. Close the client-side activation path. The function object is preserved
--    for rollback/service use; only its client execute privileges are removed.
-- ---------------------------------------------------------------------------
revoke all on function public.easyfleet_pay_subscription(uuid, text, text, uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.easyfleet_pay_subscription(uuid, text, text, uuid, text, text)
  to service_role;

notify pgrst, 'reload schema';

commit;
