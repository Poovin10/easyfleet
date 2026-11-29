-- EasyFleet Phase 2 reliability-hardening backend tests.
--
-- Static test script for a disposable Supabase test database: everything runs
-- inside one transaction that is rolled back, so no test data persists.
-- NOT EXECUTED against a live database by the author of this file.
-- Role simulation: SET LOCAL ROLE authenticated + request.jwt.claims.

begin;

create temp table test_results (seq serial, name text, ok boolean, detail text);
grant all on test_results to public;
grant usage, select on sequence test_results_seq_seq to public;

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

-- ---------------------------------------------------------------------------
-- Fixtures (as postgres).
-- ---------------------------------------------------------------------------
do $$
declare
  v_owner uuid := '55555555-5555-4555-8555-555555555551';
  v_driver uuid := '55555555-5555-4555-8555-555555555552';
  v_company uuid := 'aaaaaaaa-1111-4111-8111-111111111111';
  v_driver_account uuid := 'dddddddd-1111-4111-8111-111111111111';
begin
  insert into auth.users (
    id, instance_id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data
  ) values
    (v_owner, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'reliability-owner@test.easyfleet', 'x', now(), now(), now(),
     '{"provider":"email","providers":["email"]}', '{}'),
    (v_driver, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'reliability-driver@test.easyfleet', 'x', now(), now(), now(),
     '{"provider":"email","providers":["email"]}', '{}');

  insert into public.companies (id, name, legal_name, status)
  values (v_company, 'Reliability Test Co', 'Reliability Test Co', 'ACTIVE');

  insert into public.company_memberships (company_id, user_id, role, status)
  values (v_company, v_owner, 'OWNER', 'ACTIVE');

  insert into public.driver_accounts (id, auth_user_id, display_name, identity_status)
  values (v_driver_account, v_driver, 'Reliability Test Driver', 'PENDING');

  insert into public.fleet_trips (
    id, company_id, origin, destination, scheduled_date, driver_account_id, status
  ) values
    ('cccccccc-1111-4111-8111-111111111111', v_company, 'Kochi', 'Chennai', current_date, v_driver_account, 'IN_TRANSIT'),
    ('cccccccc-1111-4111-8111-111111111112', v_company, 'Kochi', 'Chennai', current_date, v_driver_account, 'COMPLETED'),
    ('cccccccc-1111-4111-8111-111111111113', v_company, 'Kochi', 'Chennai', current_date, v_driver_account, 'CANCELLED'),
    ('cccccccc-1111-4111-8111-111111111114', v_company, 'Kochi', 'Chennai', current_date, v_driver_account, 'CLOSURE_PENDING');

  insert into fx values ('company_id', v_company), ('driver_account_id', v_driver_account);
end $$;

-- ---------------------------------------------------------------------------
-- Assigned driver: breadcrumb guard.
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"55555555-5555-4555-8555-555555555552","role":"authenticated"}';

do $$
declare
  v_trip uuid := 'cccccccc-1111-4111-8111-111111111111';
  v_breadcrumb uuid := 'eeeeeeee-1111-4111-8111-111111111111';
  v_key uuid := 'eeeeeeee-1111-4111-8111-111111111112';
  v_return uuid;
begin
  v_return := public.easyfleet_capture_breadcrumb(
    v_trip, v_breadcrumb, 9.9312, 76.2673, now(), v_key, 8
  );
  insert into test_results(name, ok, detail)
  select 'breadcrumb accepted for IN_TRANSIT',
         v_return = v_breadcrumb
         and exists (
           select 1 from public.trip_location_breadcrumbs
           where id = v_breadcrumb and trip_id = v_trip and idempotency_key = v_key
         ),
         '';

  -- The pre-existing replay check is unchanged and still returns the first id.
  insert into test_results(name, ok, detail)
  select 'breadcrumb idempotency preserved',
         public.easyfleet_capture_breadcrumb(
           v_trip, gen_random_uuid(), 9.94, 76.27, now(), v_key, 8
         ) = v_breadcrumb,
         '';
end $$;

do $$
declare
  v_completed uuid := 'cccccccc-1111-4111-8111-111111111112';
  v_cancelled uuid := 'cccccccc-1111-4111-8111-111111111113';
  v_closure uuid := 'cccccccc-1111-4111-8111-111111111114';
begin
  begin
    perform public.easyfleet_capture_breadcrumb(
      v_completed, gen_random_uuid(), 9.9312, 76.2673, now(), gen_random_uuid(), 8
    );
    insert into test_results(name, ok, detail)
    values ('breadcrumb rejected for COMPLETED', false, 'no exception raised');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('breadcrumb rejected for COMPLETED', sqlerrm ilike '%COMPLETED%', sqlerrm);
  end;

  begin
    perform public.easyfleet_capture_breadcrumb(
      v_cancelled, gen_random_uuid(), 9.9312, 76.2673, now(), gen_random_uuid(), 8
    );
    insert into test_results(name, ok, detail)
    values ('breadcrumb rejected for CANCELLED', false, 'no exception raised');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('breadcrumb rejected for CANCELLED', sqlerrm ilike '%CANCELLED%', sqlerrm);
  end;

  begin
    perform public.easyfleet_capture_breadcrumb(
      v_closure, gen_random_uuid(), 9.9312, 76.2673, now(), gen_random_uuid(), 8
    );
    insert into test_results(name, ok, detail)
    values ('breadcrumb rejected for CLOSURE_PENDING', false, 'no exception raised');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('breadcrumb rejected for CLOSURE_PENDING', sqlerrm ilike '%CLOSURE_PENDING%', sqlerrm);
  end;

  insert into test_results(name, ok, detail)
  select 'no breadcrumb rows written to terminal trips',
         not exists (
           select 1 from public.trip_location_breadcrumbs
           where trip_id in (v_completed, v_cancelled, v_closure)
         ),
         '';
end $$;

reset role;

-- ---------------------------------------------------------------------------
-- Company owner: legacy and idempotent manual-driver calls.
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"55555555-5555-4555-8555-555555555551","role":"authenticated"}';

do $$
declare
  v_company uuid;
  v_driver uuid;
begin
  select v into v_company from fx where k = 'company_id';

  -- Old 4-argument call path (the key argument defaults to NULL).
  v_driver := public.easyfleet_add_manual_company_driver(
    v_company, 'Legacy Manual Driver', '+919876543210', 'LEG-1'
  );
  insert into test_results(name, ok, detail)
  select 'old 4-arg manual driver call still works',
         v_driver is not null
         and exists (
           select 1 from public.driver_accounts
           where id = v_driver and auth_user_id is null and display_name = 'Legacy Manual Driver'
         )
         and exists (
           select 1 from public.company_drivers
           where company_id = v_company and driver_account_id = v_driver
         ),
         '';
  insert into test_results(name, ok, detail)
  select 'legacy manual driver audit uses fresh key',
         exists (
           select 1 from public.fleet_audit_events
           where company_id = v_company
             and event_type = 'MANUAL_DRIVER_ADDED'
             and entity_type = 'COMPANY_DRIVER'
             and details ->> 'driver_account_id' = v_driver::text
             and idempotency_key is not null
         ),
         'audit event written with a generated key';
end $$;

do $$
declare
  v_company uuid;
  v_key uuid := '77777777-7777-4777-8777-777777777777';
  v_first uuid;
  v_replay uuid;
  v_events integer;
begin
  select v into v_company from fx where k = 'company_id';

  v_first := public.easyfleet_add_manual_company_driver(
    v_company, 'Replay Driver', '+919876543211', 'RPL-1', v_key
  );
  -- Same key, changed payload: must replay the original account id.
  v_replay := public.easyfleet_add_manual_company_driver(
    v_company, 'Replay Driver Changed', '+919999999999', 'RPL-2', v_key
  );
  insert into test_results(name, ok, detail)
  select '5-arg replay returns same id', v_replay = v_first, '';

  select count(*) into v_events
  from public.fleet_audit_events
  where company_id = v_company and idempotency_key = v_key;
  insert into test_results(name, ok, detail)
  select '5-arg replay creates one audit event', v_events = 1, 'events=' || v_events;
  insert into test_results(name, ok, detail)
  select 'client key recorded in audit event',
         exists (
           select 1 from public.fleet_audit_events
           where company_id = v_company
             and idempotency_key = v_key
             and event_type = 'MANUAL_DRIVER_ADDED'
             and details ->> 'driver_account_id' = v_first::text
         ),
         '';
end $$;

reset role;

-- ---------------------------------------------------------------------------
-- Bounded-read index existence checks.
-- ---------------------------------------------------------------------------
do $$
begin
  insert into test_results(name, ok, detail)
  select 'index: trip_location_breadcrumbs (trip_id, recorded_at desc)',
         exists (
           select 1 from pg_indexes
           where schemaname = 'public'
             and tablename = 'trip_location_breadcrumbs'
             and indexname = 'idx_trip_loc_breadcrumbs_trip_date'
         ),
         '';
  insert into test_results(name, ok, detail)
  select 'index: fleet_audit_events (company_id, entity_type, entity_id, received_at desc)',
         exists (
           select 1 from pg_indexes
           where schemaname = 'public'
             and tablename = 'fleet_audit_events'
             and indexname = 'fleet_audit_events_company_entity_idx'
         ),
         '';
end $$;

select name, ok, detail from test_results order by seq;

rollback;
