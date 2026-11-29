-- Rollback for 20261129000300_reliability_hardening.sql.
--
-- Restores the two pre-hardening RPC bodies and removes only objects that the
-- hardening migration itself created. No table rows are deleted or rewritten,
-- and pre-existing indexes/constraints with the same names are left in place.

begin;

-- ---------------------------------------------------------------------------
-- 1. Restore the original breadcrumb RPC (no trip-status guard).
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
-- 2. Restore the original 4-argument manual-driver RPC.
-- ---------------------------------------------------------------------------
drop function if exists public.easyfleet_add_manual_company_driver(uuid, text, text, text, uuid);

create or replace function public.easyfleet_add_manual_company_driver(
  p_company_id uuid,
  p_display_name text,
  p_phone_e164 text default null,
  p_local_driver_code text default null
) returns uuid
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_driver_account_id uuid;
  v_company_driver_id uuid;
  v_name text;
  v_phone text;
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

  insert into public.driver_accounts (
    auth_user_id, display_name, phone_e164, identity_status
  ) values (null, v_name, v_phone, 'PENDING')
  returning id into v_driver_account_id;

  v_company_driver_id := public.easyfleet_add_company_driver(
    p_company_id, v_driver_account_id, p_local_driver_code
  );

  perform public.easyfleet_write_audit_event(
    p_company_id,
    'COMPANY_DRIVER',
    v_company_driver_id,
    'MANUAL_DRIVER_ADDED',
    gen_random_uuid(),
    jsonb_build_object(
      'driver_account_id', v_driver_account_id,
      'display_name', v_name
    )
  );

  return v_driver_account_id;
end;
$$;

revoke all on function public.easyfleet_add_manual_company_driver(uuid, text, text, text) from public;
grant execute on function public.easyfleet_add_manual_company_driver(uuid, text, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Drop the accuracy constraint only if this migration added it.
-- ---------------------------------------------------------------------------
do $$
declare
  v_comment text;
begin
  select obj_description(con.oid, 'pg_constraint') into v_comment
  from pg_constraint as con
  where con.conrelid = 'public.trip_location_breadcrumbs'::regclass
    and con.conname = 'trip_location_breadcrumbs_accuracy_nonneg_check';

  if v_comment = 'added by 20261129000300_reliability_hardening' then
    execute 'alter table public.trip_location_breadcrumbs '
         || 'drop constraint if exists trip_location_breadcrumbs_accuracy_nonneg_check';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 4. Drop indexes only if this migration added them (catalog marker check).
-- ---------------------------------------------------------------------------
do $$
declare
  v_index record;
begin
  for v_index in
    select c.relname as indexname,
           obj_description(c.oid, 'pg_class') as index_comment
    from pg_class as c
    join pg_namespace as n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'i'
      and c.relname in (
        'idx_trip_loc_breadcrumbs_trip_date',
        'fleet_audit_events_company_entity_idx'
      )
  loop
    if v_index.index_comment = 'added by 20261129000300_reliability_hardening' then
      execute format('drop index if exists public.%I', v_index.indexname);
    end if;
  end loop;
end $$;

notify pgrst, 'reload schema';

commit;
