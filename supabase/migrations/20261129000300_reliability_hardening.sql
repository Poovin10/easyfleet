-- EasyFleet Phase 2 backend reliability hardening (2026-11-29).
--
-- Additive and reversible:
--   * replaces the breadcrumb RPC body with a server-side trip-status guard;
--   * adds an optional client idempotency key to the manual-driver RPC;
--   * adds read indexes and one guarded, non-destructive CHECK constraint.
-- No rows are inserted, updated or deleted by this migration, and no live
-- database is contacted by writing this file.

begin;

-- ---------------------------------------------------------------------------
-- 1. Breadcrumb capture: same contract + terminal-trip guard.
--    The original auth, relationship, coordinate and idempotency checks are
--    preserved verbatim; only the status guard below is new.
-- ---------------------------------------------------------------------------
create or replace function public.easyfleet_capture_breadcrumb(
  p_trip_id uuid,
  p_breadcrumb_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_recorded_at timestamptz,
  p_idempotency_key uuid,
  p_accuracy_meters double precision default 0
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_trip public.fleet_trips%rowtype;
  v_existing uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_breadcrumb_id is null or p_idempotency_key is null then
    raise exception 'Breadcrumb ID and idempotency key required';
  end if;
  if p_latitude is null or p_latitude < -90 or p_latitude > 90
     or p_longitude is null or p_longitude < -180 or p_longitude > 180 then
    raise exception 'Invalid coordinates';
  end if;

  select * into v_trip from public.fleet_trips where id = p_trip_id;
  if not found then raise exception 'Trip not found'; end if;
  if v_trip.driver_account_id is null or not public.is_driver_account_owner(v_trip.driver_account_id) then
    raise exception 'Assigned driver permission required';
  end if;

  -- New server-side guard: telemetry is only accepted while the trip is live.
  if v_trip.status in ('COMPLETED', 'CANCELLED', 'CLOSURE_PENDING') then
    raise exception 'Cannot capture breadcrumbs for a % trip', v_trip.status;
  elsif v_trip.status is null or v_trip.status not in ('ASSIGNED', 'IN_TRANSIT') then
    raise exception 'Breadcrumbs require an ASSIGNED or IN_TRANSIT trip (current status: %)', v_trip.status;
  end if;

  select id into v_existing from public.trip_location_breadcrumbs
  where idempotency_key = p_idempotency_key;
  if v_existing is not null then
    return v_existing;
  end if;

  insert into public.trip_location_breadcrumbs (
    id, trip_id, latitude, longitude, accuracy_meters, recorded_at,
    source, idempotency_key
  ) values (
    p_breadcrumb_id, p_trip_id, p_latitude, p_longitude,
    coalesce(p_accuracy_meters, 0), coalesce(p_recorded_at, now()),
    'DRIVER_PHONE', p_idempotency_key
  )
  on conflict (id) do nothing;
  return p_breadcrumb_id;
end;
$$;
revoke all on function public.easyfleet_capture_breadcrumb(uuid, uuid, double precision, double precision, timestamptz, uuid, double precision) from public;
grant execute on function public.easyfleet_capture_breadcrumb(uuid, uuid, double precision, double precision, timestamptz, uuid, double precision) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Manual company driver: add a trailing optional client idempotency key.
--    PostgreSQL cannot change an argument count with CREATE OR REPLACE, so the
--    4-argument signature is replaced by a single 5-argument function whose
--    last argument defaults to NULL. Four-argument callers (including
--    PostgREST named-argument calls) keep working without ambiguity; the
--    rollback file restores the original 4-argument body.
-- ---------------------------------------------------------------------------
drop function if exists public.easyfleet_add_manual_company_driver(uuid, text, text, text);

create or replace function public.easyfleet_add_manual_company_driver(
  p_company_id uuid,
  p_display_name text,
  p_phone_e164 text default null,
  p_local_driver_code text default null,
  p_idempotency_key uuid default null
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_driver_account_id uuid;
  v_company_driver_id uuid;
  v_existing_driver_account_id uuid;
  v_name text;
  v_phone text;
  v_audit_key uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;
  if not public.is_company_manager(p_company_id) then
    raise exception 'Active OWNER or ADMIN company membership required';
  end if;

  v_name := nullif(btrim(coalesce(p_display_name, '')), '');
  if v_name is null then
    raise exception 'Driver name is required';
  end if;

  v_phone := nullif(btrim(coalesce(p_phone_e164, '')), '');
  if v_phone is not null and v_phone !~ '^\+?[0-9][0-9 ()-]{5,18}$' then
    raise exception 'Enter a valid phone number';
  end if;

  -- Function-level replay protection only: no unique constraint is added and
  -- no existing duplicate row is changed or removed.
  if p_idempotency_key is not null then
    perform pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended(
        'easyfleet_manual_driver:' || p_company_id::text || ':' || p_idempotency_key::text,
        0
      )
    );

    select case
             when cd.driver_account_id is not null then cd.driver_account_id
             when (ae.details ->> 'driver_account_id') ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
               then (ae.details ->> 'driver_account_id')::uuid
             else null
           end
      into v_existing_driver_account_id
      from public.fleet_audit_events as ae
      left join public.company_drivers as cd
        on cd.id = ae.entity_id
       and cd.company_id = ae.company_id
     where ae.company_id = p_company_id
       and ae.entity_type = 'COMPANY_DRIVER'
       and ae.event_type = 'MANUAL_DRIVER_ADDED'
       and ae.idempotency_key = p_idempotency_key
     order by ae.received_at desc, ae.id desc
     limit 1;

    if v_existing_driver_account_id is not null then
      return v_existing_driver_account_id;
    end if;

    if exists (
      select 1 from public.fleet_audit_events
      where company_id = p_company_id and idempotency_key = p_idempotency_key
    ) then
      raise exception 'Idempotency key already used for a different request in this company';
    end if;
  end if;

  insert into public.driver_accounts (
    auth_user_id, display_name, phone_e164, identity_status
  ) values (null, v_name, v_phone, 'PENDING')
  returning id into v_driver_account_id;

  v_company_driver_id := public.easyfleet_add_company_driver(
    p_company_id, v_driver_account_id, p_local_driver_code
  );

  -- Legacy calls keep a fresh key; supplied keys are recorded verbatim.
  v_audit_key := coalesce(p_idempotency_key, gen_random_uuid());
  perform public.easyfleet_write_audit_event(
    p_company_id,
    'COMPANY_DRIVER',
    v_company_driver_id,
    'MANUAL_DRIVER_ADDED',
    v_audit_key,
    jsonb_build_object(
      'driver_account_id', v_driver_account_id,
      'display_name', v_name
    )
  );

  return v_driver_account_id;
end;
$$;

revoke all on function public.easyfleet_add_manual_company_driver(uuid, text, text, text, uuid) from public;
grant execute on function public.easyfleet_add_manual_company_driver(uuid, text, text, text, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Bounded read indexes. Both indexes already exist in the documented
--    baseline; the guards make this a no-op there. An index is only tagged
--    when this migration creates it, so rollback cannot drop a pre-existing
--    index that happens to have the same name.
-- ---------------------------------------------------------------------------
do $$
begin
  if not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and tablename = 'trip_location_breadcrumbs'
      and replace(indexdef, ' ', '') like '%(trip_id,recorded_atDESC)%'
  ) and not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and tablename = 'trip_location_breadcrumbs'
      and indexname = 'idx_trip_loc_breadcrumbs_trip_date'
  ) then
    execute 'create index idx_trip_loc_breadcrumbs_trip_date '
         || 'on public.trip_location_breadcrumbs (trip_id, recorded_at desc)';
    execute 'comment on index public.idx_trip_loc_breadcrumbs_trip_date is '
         || '''added by 20261129000300_reliability_hardening''';
  end if;

  if not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and tablename = 'fleet_audit_events'
      and replace(indexdef, ' ', '') like '%(company_id,entity_type,entity_id,received_atDESC)%'
  ) and not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and tablename = 'fleet_audit_events'
      and indexname = 'fleet_audit_events_company_entity_idx'
  ) then
    execute 'create index fleet_audit_events_company_entity_idx '
         || 'on public.fleet_audit_events (company_id, entity_type, entity_id, received_at desc)';
    execute 'comment on index public.fleet_audit_events_company_entity_idx is '
         || '''added by 20261129000300_reliability_hardening''';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 4. Guarded accuracy constraint: only added when no existing row violates
--    it. Nothing is rewritten or deleted; if the table contains negative
--    accuracy sentinels this is a no-op.
-- ---------------------------------------------------------------------------
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.trip_location_breadcrumbs'::regclass
      and conname = 'trip_location_breadcrumbs_accuracy_nonneg_check'
  ) and not exists (
    select 1 from public.trip_location_breadcrumbs where accuracy_meters < 0
  ) then
    execute 'alter table public.trip_location_breadcrumbs add constraint '
         || 'trip_location_breadcrumbs_accuracy_nonneg_check '
         || 'check (accuracy_meters >= 0)';
    execute 'comment on constraint trip_location_breadcrumbs_accuracy_nonneg_check '
         || 'on public.trip_location_breadcrumbs is '
         || '''added by 20261129000300_reliability_hardening''';
  end if;
end $$;

notify pgrst, 'reload schema';

commit;
