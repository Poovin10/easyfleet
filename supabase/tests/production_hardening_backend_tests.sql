-- EasyFleet production-hardening backend test suite: admin pricing + payment
-- capture security. Mirrors phase2_backend_tests.sql conventions:
--   * one transaction, rolled back at the end (no test data persists);
--   * temp test_results table with named assertions;
--   * SET LOCAL ROLE authenticated + request.jwt.claims for user simulation.
--
-- NOT EXECUTED HERE: running this file requires a local Supabase/Postgres DB
-- with the two 20261129 migrations applied. No live project was contacted.

begin;

create temp table test_results (seq serial, name text, ok boolean, detail text);
grant all on test_results to public;
grant usage, select on sequence test_results_seq_seq to public;

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

create temp table tx (k text primary key, v timestamptz);
grant all on tx to public;

-- ---------------------------------------------------------------------------
-- Fixtures (as postgres). No existing production identity is reused.
-- ---------------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email, encrypted_password,
  email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data)
values
  ('55510001-0000-4000-8000-000000000001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'hardening-owner@test.easyfleet', 'x', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Hardening Owner"}'),
  ('55510002-0000-4000-8000-000000000002', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'hardening-admin@test.easyfleet', 'x', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Hardening Company Admin"}'),
  ('55510003-0000-4000-8000-000000000003', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'hardening-member@test.easyfleet', 'x', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Hardening Company Member"}'),
  ('55510004-0000-4000-8000-000000000004', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'hardening-pricing@test.easyfleet', 'x', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Hardening Pricing Admin"}'),
  ('55510005-0000-4000-8000-000000000005', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'hardening-outsider@test.easyfleet', 'x', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Hardening Outsider"}'),
  ('55510006-0000-4000-8000-000000000006', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'hardening-owner2@test.easyfleet', 'x', now(), now(), now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Hardening Owner Two"}');

-- Company A (owner) and company B (second tenant for company-mismatch tests).
set local role authenticated;
set local request.jwt.claims = '{"sub":"55510001-0000-4000-8000-000000000001","role":"authenticated"}';
do $$
begin
  perform public.easyfleet_create_company(
    'aaaa0001-0000-4000-8000-000000000001', 'Hardening Transport A', 'Hardening Transport A Pvt Ltd'
  );
end $$;
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"55510006-0000-4000-8000-000000000006","role":"authenticated"}';
do $$
begin
  perform public.easyfleet_create_company(
    'aaaa0002-0000-4000-8000-000000000002', 'Hardening Transport B', 'Hardening Transport B Pvt Ltd'
  );
end $$;
reset role;

-- Company A additional memberships (server-side fixture) + pricing admin roster.
insert into public.company_memberships (id, company_id, user_id, role, status)
values
  (gen_random_uuid(), 'aaaa0001-0000-4000-8000-000000000001', '55510002-0000-4000-8000-000000000002', 'ADMIN', 'ACTIVE'),
  (gen_random_uuid(), 'aaaa0001-0000-4000-8000-000000000001', '55510003-0000-4000-8000-000000000003', 'DISPATCHER', 'ACTIVE');

insert into public.platform_pricing_admins (user_id, note)
values ('55510004-0000-4000-8000-000000000004', 'Hardening test pricing admin');

-- A second plan lets the renewal test change price within one test transaction
-- (now() is fixed per transaction, so each plan needs its own effective dates).
insert into public.subscription_plans (id, name, price_inr, duration_days, currency, is_active)
values ('HARDENING_RENEWAL_PLAN', 'Hardening Renewal Plan', 100.00, 7, 'INR', true);

insert into fx values ('company_a', 'aaaa0001-0000-4000-8000-000000000001');
insert into fx values ('company_b', 'aaaa0002-0000-4000-8000-000000000002');

-- ---------------------------------------------------------------------------
-- 1. Admin price set / history / immutability / future overlap.
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"55510004-0000-4000-8000-000000000004","role":"authenticated"}';

do $$
declare
  v_key uuid := '66660001-0000-4000-8000-000000000001';
  v_future_key uuid := '66660002-0000-4000-8000-000000000002';
  v_conflict_key uuid := '66660003-0000-4000-8000-000000000003';
  v_id uuid;
  v_amount bigint;
  v_amount_text text;
  v_next bigint;
  v_rows bigint;
begin
  v_id := public.easyfleet_set_subscription_pricing(
    'TRANSPORTER_MONTHLY', 175000, 'INR', now(), v_key, 'hardening price'
  );
  insert into test_results(name, ok, detail)
  values ('admin price set returns history id', v_id is not null, v_id::text);

  insert into test_results(name, ok, detail)
  select 'admin price replay is idempotent',
         public.easyfleet_set_subscription_pricing(
           'TRANSPORTER_MONTHLY', 175000, 'INR', now(), v_key, 'hardening price'
         ) = v_id
         and (select count(*) from public.subscription_price_history where idempotency_key = v_key) = 1,
         '';

  select amount_minor, amount into v_amount, v_amount_text
  from public.easyfleet_get_subscription_pricing('TRANSPORTER_MONTHLY');
  insert into test_results(name, ok, detail)
  values ('price reader derives from history', v_amount = 175000 and v_amount_text = '1750.00',
          v_amount || '/' || v_amount_text);

  select count(*) into v_rows
  from public.easyfleet_list_subscription_pricing_history('TRANSPORTER_MONTHLY', 50)
  where id = v_id and amount_minor = 175000 and currency = 'INR' and changed_by is not null;
  insert into test_results(name, ok, detail)
  values ('admin history lists changed price', v_rows = 1, 'rows=' || v_rows);

  perform public.easyfleet_set_subscription_pricing(
    'TRANSPORTER_MONTHLY', 200000, 'INR', now() + interval '2 days', v_future_key, 'future price'
  );
  select next_amount_minor into v_next
  from public.easyfleet_get_subscription_pricing('TRANSPORTER_MONTHLY');
  insert into test_results(name, ok, detail)
  values ('scheduled future price exposed as next', v_next = 200000, 'next=' || coalesce(v_next::text, 'null'));

  begin
    perform public.easyfleet_set_subscription_pricing(
      'TRANSPORTER_MONTHLY', 210000, 'INR', now() + interval '3 days', v_conflict_key, 'second future'
    );
    insert into test_results(name, ok, detail)
    values ('overlapping future price rejected', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('overlapping future price rejected', sqlerrm like 'FUTURE_PRICE_CHANGE_ALREADY_SCHEDULED%', sqlerrm);
  end;

  begin
    perform public.easyfleet_set_subscription_pricing(
      'TRANSPORTER_MONTHLY', -1, 'INR', now(), gen_random_uuid(), null
    );
    insert into test_results(name, ok, detail) values ('negative minor units rejected', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('negative minor units rejected', sqlerrm like 'AMOUNT_MINOR_MUST_BE_POSITIVE%', sqlerrm);
  end;

  begin
    perform public.easyfleet_set_subscription_pricing(
      'TRANSPORTER_MONTHLY', 175000, 'USD', now(), gen_random_uuid(), null
    );
    insert into test_results(name, ok, detail) values ('non-INR currency rejected', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('non-INR currency rejected', sqlerrm like 'UNSUPPORTED_CURRENCY%', sqlerrm);
  end;

  insert into fx values ('price_history_id', v_id);
end $$;

reset role;

do $$
declare v_id uuid;
begin
  select v into v_id from fx where k = 'price_history_id';
  begin
    update public.subscription_price_history set amount_minor = 1 where id = v_id;
    insert into test_results(name, ok, detail) values ('price history immutable on update', false, 'update succeeded');
  exception when others then
    insert into test_results(name, ok, detail) values ('price history immutable on update', true, sqlerrm);
  end;
  begin
    delete from public.subscription_price_history where id = v_id;
    insert into test_results(name, ok, detail) values ('price history immutable on delete', false, 'delete succeeded');
  exception when others then
    insert into test_results(name, ok, detail) values ('price history immutable on delete', true, sqlerrm);
  end;
end $$;

-- ---------------------------------------------------------------------------
-- 2. Ordinary owner / company admin / company member cannot administer price
--    or read the admin payment list.
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"55510001-0000-4000-8000-000000000001","role":"authenticated"}';
do $$
declare v_rows bigint;
begin
  begin
    perform public.easyfleet_set_subscription_pricing(
      'TRANSPORTER_MONTHLY', 1, 'INR', now(), gen_random_uuid(), null
    );
    insert into test_results(name, ok, detail) values ('company OWNER cannot set price', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('company OWNER cannot set price', sqlerrm like 'PRICING_ADMIN_REQUIRED%', sqlerrm);
  end;
  begin
    perform public.easyfleet_list_subscription_pricing_history();
    insert into test_results(name, ok, detail) values ('company OWNER cannot list history', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('company OWNER cannot list history', sqlerrm like 'PRICING_ADMIN_REQUIRED%', sqlerrm);
  end;
  begin
    perform public.easyfleet_list_admin_payments();
    insert into test_results(name, ok, detail) values ('company OWNER cannot list admin payments', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('company OWNER cannot list admin payments', sqlerrm like 'PRICING_ADMIN_REQUIRED%', sqlerrm);
  end;
  select count(*) into v_rows from public.subscription_price_history;
  insert into test_results(name, ok, detail)
  values ('RLS hides price history from company OWNER', v_rows = 0, 'rows=' || v_rows);
  select count(*) into v_rows from public.platform_pricing_admins;
  insert into test_results(name, ok, detail)
  values ('RLS hides pricing roster from company OWNER', v_rows = 0, 'rows=' || v_rows);
end $$;
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"55510002-0000-4000-8000-000000000002","role":"authenticated"}';
do $$
begin
  begin
    perform public.easyfleet_set_subscription_pricing(
      'TRANSPORTER_MONTHLY', 1, 'INR', now(), gen_random_uuid(), null
    );
    insert into test_results(name, ok, detail) values ('company ADMIN cannot set price', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('company ADMIN cannot set price', sqlerrm like 'PRICING_ADMIN_REQUIRED%', sqlerrm);
  end;
  begin
    perform public.easyfleet_list_admin_payments();
    insert into test_results(name, ok, detail) values ('company ADMIN cannot list admin payments', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('company ADMIN cannot list admin payments', sqlerrm like 'PRICING_ADMIN_REQUIRED%', sqlerrm);
  end;
end $$;
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"55510003-0000-4000-8000-000000000003","role":"authenticated"}';
do $$
begin
  begin
    perform public.easyfleet_set_subscription_pricing(
      'TRANSPORTER_MONTHLY', 1, 'INR', now(), gen_random_uuid(), null
    );
    insert into test_results(name, ok, detail) values ('company member cannot set price', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('company member cannot set price', sqlerrm like 'PRICING_ADMIN_REQUIRED%', sqlerrm);
  end;
  begin
    perform public.easyfleet_list_admin_payments();
    insert into test_results(name, ok, detail) values ('company member cannot list admin payments', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('company member cannot list admin payments', sqlerrm like 'PRICING_ADMIN_REQUIRED%', sqlerrm);
  end;
end $$;
reset role;

-- ---------------------------------------------------------------------------
-- 3. PENDING payment request: authoritative snapshot, no subscription change.
-- ---------------------------------------------------------------------------
do $$
declare v_until timestamptz;
begin
  select valid_until into v_until
  from public.company_subscriptions
  where company_id = 'aaaa0001-0000-4000-8000-000000000001';
  insert into tx values ('trial_until', v_until);
end $$;

set local role authenticated;
set local request.jwt.claims = '{"sub":"55510001-0000-4000-8000-000000000001","role":"authenticated"}';
do $$
declare
  v_payment uuid;
  v_key uuid := '77770001-0000-4000-8000-000000000001';
  v_status text;
  v_minor bigint;
  v_currency text;
  v_plan text;
  v_source text;
  v_change_id uuid;
  v_count bigint;
  v_status_sub text;
  v_until timestamptz;
  v_original_until timestamptz;
begin
  v_payment := public.easyfleet_request_subscription_payment(
    'aaaa0001-0000-4000-8000-000000000001', 'TRANSPORTER_MONTHLY', 'RAZORPAY',
    null, 'hardening request', v_key
  );
  insert into fx values ('payment_request_1', v_payment);

  select status, amount_minor, price_currency,
         pricing_snapshot ->> 'plan_id', pricing_snapshot ->> 'source', price_change_id
  into v_status, v_minor, v_currency, v_plan, v_source, v_change_id
  from public.payment_transactions where id = v_payment;

  insert into test_results(name, ok, detail)
  values ('payment request is PENDING', v_status = 'PENDING', coalesce(v_status, 'null'));
  insert into test_results(name, ok, detail)
  values ('payment snapshots authoritative minor amount', v_minor = 175000 and v_currency = 'INR',
          coalesce(v_minor::text, 'null') || '/' || coalesce(v_currency, 'null'));
  insert into test_results(name, ok, detail)
  values ('payment snapshot references history row', v_change_id is not null and v_plan = 'TRANSPORTER_MONTHLY' and v_source = 'PRICING_HISTORY',
          coalesce(v_source, 'null'));

  select status, valid_until into v_status_sub, v_until
  from public.company_subscriptions
  where company_id = 'aaaa0001-0000-4000-8000-000000000001';
  select v into v_original_until from tx where k = 'trial_until';
  insert into test_results(name, ok, detail)
  values ('request does not change subscription', v_status_sub = 'TRIAL' and v_until = v_original_until,
          coalesce(v_status_sub, 'null'));

  insert into test_results(name, ok, detail)
  select 'payment request replay returns same id',
         public.easyfleet_request_subscription_payment(
           'aaaa0001-0000-4000-8000-000000000001', 'TRANSPORTER_MONTHLY', 'RAZORPAY',
           null, 'hardening request', v_key
         ) = v_payment, '';
  select count(*) into v_count from public.payment_transactions where idempotency_key = v_key;
  insert into test_results(name, ok, detail)
  values ('payment replay creates no second row', v_count = 1, 'rows=' || v_count);
  select valid_until into v_until
  from public.company_subscriptions
  where company_id = 'aaaa0001-0000-4000-8000-000000000001';
  insert into test_results(name, ok, detail)
  values ('payment replay never extends subscription', v_until = v_original_until, '');

  begin
    perform public.easyfleet_pay_subscription(
      'aaaa0001-0000-4000-8000-000000000001', 'TRANSPORTER_MONTHLY', 'MANUAL', gen_random_uuid()
    );
    insert into test_results(name, ok, detail) values ('client cannot call old activation RPC', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('client cannot call old activation RPC', sqlerrm like '%permission denied%', sqlerrm);
  end;
end $$;
reset role;

-- ---------------------------------------------------------------------------
-- 4. Office/pricing admin approval captures once; duplicates do not extend.
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"55510004-0000-4000-8000-000000000004","role":"authenticated"}';
do $$
declare
  v_payment uuid;
  v_sub uuid;
  v_sub_again uuid;
  v_linked_sub uuid;
  v_status text;
  v_until timestamptz;
  v_trial_until timestamptz;
  v_captures bigint;
begin
  select v into v_payment from fx where k = 'payment_request_1';
  select v into v_trial_until from tx where k = 'trial_until';

  v_sub := public.easyfleet_approve_subscription_payment(
    v_payment, 'rf-hardening-admin-1', 175000, 'INR',
    '88880001-0000-4000-8000-000000000001', 'approved by pricing admin'
  );
  insert into fx values ('subscription_id', v_sub);

  select status, subscription_id into v_status, v_linked_sub
  from public.payment_transactions where id = v_payment;
  insert into test_results(name, ok, detail)
  values ('admin approval marks payment CAPTURED', v_status = 'CAPTURED', coalesce(v_status, 'null'));
  insert into test_results(name, ok, detail)
  values ('captured payment links to purchased subscription', v_linked_sub = v_sub,
          coalesce(v_linked_sub::text, 'null'));

  select status, valid_until into v_status, v_until
  from public.company_subscriptions where id = v_sub;
  insert into test_results(name, ok, detail)
  values ('first capture activates and extends subscription',
          v_status = 'ACTIVE' and v_until > v_trial_until, coalesce(v_status, 'null'));
  insert into tx values ('captured_until', v_until);

  select count(*) into v_captures
  from public.subscription_payment_captures where payment_id = v_payment;
  insert into test_results(name, ok, detail)
  values ('exactly one capture row', v_captures = 1, 'rows=' || v_captures);

  v_sub_again := public.easyfleet_approve_subscription_payment(
    v_payment, 'rf-hardening-admin-1', 175000, 'INR',
    '88880001-0000-4000-8000-000000000001', 'approved by pricing admin'
  );
  select valid_until into v_until from public.company_subscriptions where id = v_sub;
  insert into test_results(name, ok, detail)
  values ('duplicate approval does not extend twice',
          v_sub_again = v_sub and v_until = (select v from tx where k = 'captured_until'), '');

  begin
    perform public.easyfleet_approve_subscription_payment(
      v_payment, 'rf-hardening-admin-1', 175000, 'INR',
      '88880002-0000-4000-8000-000000000002', 'different key'
    );
    insert into test_results(name, ok, detail) values ('second approval key cannot re-capture', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('second approval key cannot re-capture', sqlerrm like 'CAPTURE_MISMATCH%', sqlerrm);
  end;
end $$;
reset role;

-- ---------------------------------------------------------------------------
-- 5. Webhook: service_role only, durable event inbox, replay idempotency.
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"55510001-0000-4000-8000-000000000001","role":"authenticated"}';
do $$
declare v_payment uuid;
begin
  v_payment := public.easyfleet_request_subscription_payment(
    'aaaa0001-0000-4000-8000-000000000001', 'TRANSPORTER_MONTHLY', 'RAZORPAY',
    null, 'webhook fixture', '77770002-0000-4000-8000-000000000002'
  );
  insert into fx values ('payment_request_webhook', v_payment);
end $$;
reset role;

set local role service_role;
set local request.jwt.claims = '{}';
do $$
declare
  v_payment uuid;
  v_sub uuid;
  v_sub_replay uuid;
  v_until_before timestamptz;
  v_until_after timestamptz;
  v_rows bigint;
  v_status text;
begin
  select v into v_payment from fx where k = 'payment_request_webhook';

  v_sub := public.easyfleet_capture_subscription_payment_webhook(
    'evt_hardening_1', v_payment, 175000, 'INR',
    'aaaa0001-0000-4000-8000-000000000001', 'pay_hardening_1', repeat('a', 64)
  );
  select status into v_status from public.payment_transactions where id = v_payment;
  select count(*) into v_rows
  from public.subscription_payment_captures
  where payment_id = v_payment and source = 'WEBHOOK';
  insert into test_results(name, ok, detail)
  values ('webhook capture marks PAYMENT CAPTURED once', v_status = 'CAPTURED' and v_rows = 1,
          coalesce(v_status, 'null') || '/captures=' || v_rows);

  select valid_until into v_until_before from public.company_subscriptions
  where id = (select v from fx where k = 'subscription_id');
  v_sub_replay := public.easyfleet_capture_subscription_payment_webhook(
    'evt_hardening_1', v_payment, 175000, 'INR',
    'aaaa0001-0000-4000-8000-000000000001', 'pay_hardening_1', repeat('a', 64)
  );
  select valid_until into v_until_after from public.company_subscriptions
  where id = (select v from fx where k = 'subscription_id');
  select count(*) into v_rows from public.subscription_payment_webhook_events where event_id = 'evt_hardening_1';
  insert into test_results(name, ok, detail)
  values ('webhook replay idempotency',
          v_sub_replay = v_sub and v_until_before = v_until_after and v_rows = 1,
          'events=' || v_rows);

  begin
    perform public.easyfleet_capture_subscription_payment_webhook(
      'evt_hardening_1', v_payment, 175000, 'INR',
      'aaaa0001-0000-4000-8000-000000000001', 'pay_hardening_1', repeat('b', 64)
    );
    insert into test_results(name, ok, detail) values ('webhook event payload immutable', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('webhook event payload immutable', sqlerrm like 'WEBHOOK_EVENT_MISMATCH%', sqlerrm);
  end;
end $$;
reset role;

-- Explicit authenticated rejection of the webhook RPC (the attempt above runs
-- as service_role and intentionally succeeds).
set local role authenticated;
set local request.jwt.claims = '{"sub":"55510004-0000-4000-8000-000000000004","role":"authenticated"}';
do $$
begin
  begin
    perform public.easyfleet_capture_subscription_payment_webhook(
      'evt_hardening_authenticated', 'aaaa0001-0000-4000-8000-000000000001', 175000, 'INR',
      'aaaa0001-0000-4000-8000-000000000001', 'pay_x', repeat('a', 64)
    );
    insert into test_results(name, ok, detail) values ('webhook RPC rejected for authenticated', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('webhook RPC rejected for authenticated', sqlerrm like '%permission denied%', sqlerrm);
  end;
end $$;
reset role;

-- ---------------------------------------------------------------------------
-- 6. Renewal uses the price snapshotted at request time. A later price change
--    never rewrites an already paid period or its captured amount.
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"55510004-0000-4000-8000-000000000004","role":"authenticated"}';
do $$
begin
  perform public.easyfleet_set_subscription_pricing(
    'HARDENING_RENEWAL_PLAN', 50000, 'INR', now() - interval '1 hour',
    '88880010-0000-4000-8000-000000000010', 'renewal initial price'
  );
end $$;
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"55510001-0000-4000-8000-000000000001","role":"authenticated"}';
do $$
declare
  v_payment uuid;
  v_purpose text;
begin
  v_payment := public.easyfleet_request_subscription_payment(
    'aaaa0001-0000-4000-8000-000000000001', 'HARDENING_RENEWAL_PLAN', 'UPI',
    null, 'renewal fixture', '77770003-0000-4000-8000-000000000003'
  );
  insert into fx values ('payment_renewal', v_payment);
  select purpose into v_purpose from public.payment_transactions where id = v_payment;
  insert into test_results(name, ok, detail)
  values ('post-capture request classified as RENEWAL', v_purpose = 'RENEWAL',
          coalesce(v_purpose, 'null'));
end $$;
reset role;

do $$
declare v_until timestamptz;
begin
  select valid_until into v_until from public.company_subscriptions
  where company_id = 'aaaa0001-0000-4000-8000-000000000001';
  insert into tx values ('before_renewal_capture', v_until);
end $$;

set local role authenticated;
set local request.jwt.claims = '{"sub":"55510004-0000-4000-8000-000000000004","role":"authenticated"}';
do $$
declare v_minor bigint;
begin
  perform public.easyfleet_set_subscription_pricing(
    'HARDENING_RENEWAL_PLAN', 60000, 'INR', now(),
    '88880011-0000-4000-8000-000000000011', 'renewal new price'
  );
  select amount_minor into v_minor
  from public.easyfleet_get_subscription_pricing('HARDENING_RENEWAL_PLAN');
  insert into test_results(name, ok, detail)
  values ('new price becomes authoritative for new requests', v_minor = 60000, 'amount=' || coalesce(v_minor::text, 'null'));
end $$;
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"55510004-0000-4000-8000-000000000004","role":"authenticated"}';
do $$
declare
  v_payment uuid;
  v_captured_minor bigint;
  v_snapshot_minor bigint;
  v_until_before timestamptz;
  v_until_after timestamptz;
  v_first_minor bigint;
  v_first_snapshot bigint;
begin
  select v into v_payment from fx where k = 'payment_renewal';
  select v into v_until_before from tx where k = 'before_renewal_capture';

  perform public.easyfleet_approve_subscription_payment(
    v_payment, 'rf-hardening-renewal-1', 50000, 'INR',
    '88880012-0000-4000-8000-000000000012', 'renewal at snapshotted price'
  );

  select amount_minor, pricing_snapshot ->> 'amount_minor'
  into v_captured_minor, v_snapshot_minor
  from public.payment_transactions where id = v_payment;
  insert into test_results(name, ok, detail)
  values ('renewal captures snapshot price, not later price',
          v_captured_minor = 50000 and v_snapshot_minor = '50000',
          coalesce(v_captured_minor::text, 'null'));

  select valid_until into v_until_after from public.company_subscriptions
  where company_id = 'aaaa0001-0000-4000-8000-000000000001';
  insert into test_results(name, ok, detail)
  values ('renewal extends from existing paid period',
          v_until_after > v_until_before
          and v_until_after <= v_until_before + interval '7 days 1 minute',
          'before=' || v_until_before || ' after=' || v_until_after);

  select amount_minor, pricing_snapshot ->> 'amount_minor'
  into v_first_minor, v_first_snapshot
  from public.payment_transactions where id = (select v from fx where k = 'payment_request_1');
  insert into test_results(name, ok, detail)
  values ('already paid period is not retroactively repriced',
          v_first_minor = 175000 and v_first_snapshot = '175000',
          coalesce(v_first_minor::text, 'null'));

  begin
    perform public.easyfleet_approve_subscription_payment(
      v_payment, 'rf-hardening-renewal-1', 60000, 'INR',
      '88880013-0000-4000-8000-000000000013', 'wrong current price'
    );
    insert into test_results(name, ok, detail) values ('approval with current price rejected', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('approval with current price rejected', sqlerrm like 'CAPTURE_MISMATCH%', sqlerrm);
  end;
end $$;
reset role;

-- ---------------------------------------------------------------------------
-- 7. Mismatched amount / currency / company are all rejected.
-- ---------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"55510001-0000-4000-8000-000000000001","role":"authenticated"}';
do $$
declare v_payment uuid;
begin
  v_payment := public.easyfleet_request_subscription_payment(
    'aaaa0001-0000-4000-8000-000000000001', 'TRANSPORTER_MONTHLY', 'MANUAL',
    null, 'mismatch fixture', '77770004-0000-4000-8000-000000000004'
  );
  insert into fx values ('payment_mismatch', v_payment);
end $$;
reset role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"55510004-0000-4000-8000-000000000004","role":"authenticated"}';
do $$
declare v_payment uuid;
begin
  select v into v_payment from fx where k = 'payment_mismatch';
  begin
    perform public.easyfleet_approve_subscription_payment(
      v_payment, 'rf-hardening-mismatch-1', 175001, 'INR',
      '88880020-0000-4000-8000-000000000020', null
    );
    insert into test_results(name, ok, detail) values ('approval amount mismatch rejected', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('approval amount mismatch rejected', sqlerrm like 'AMOUNT_MISMATCH%', sqlerrm);
  end;
  begin
    perform public.easyfleet_approve_subscription_payment(
      v_payment, 'rf-hardening-mismatch-1', 175000, 'USD',
      '88880021-0000-4000-8000-000000000021', null
    );
    insert into test_results(name, ok, detail) values ('approval currency mismatch rejected', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('approval currency mismatch rejected', sqlerrm like 'UNSUPPORTED_CURRENCY%', sqlerrm);
  end;
end $$;
reset role;

set local role service_role;
set local request.jwt.claims = '{}';
do $$
declare v_payment uuid;
begin
  select v into v_payment from fx where k = 'payment_mismatch';
  begin
    perform public.easyfleet_capture_subscription_payment_webhook(
      'evt_hardening_company_mismatch', v_payment, 175000, 'INR',
      'aaaa0002-0000-4000-8000-000000000002', 'pay_hardening_wrong_company', repeat('c', 64)
    );
    insert into test_results(name, ok, detail) values ('webhook company mismatch rejected', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('webhook company mismatch rejected', sqlerrm like 'COMPANY_MISMATCH%', sqlerrm);
  end;
  begin
    perform public.easyfleet_capture_subscription_payment_webhook(
      'evt_hardening_amount_mismatch', v_payment, 175001, 'INR',
      'aaaa0001-0000-4000-8000-000000000001', 'pay_hardening_wrong_amount', repeat('d', 64)
    );
    insert into test_results(name, ok, detail) values ('webhook amount mismatch rejected', false, 'no exception');
  exception when others then
    insert into test_results(name, ok, detail)
    values ('webhook amount mismatch rejected', sqlerrm like 'AMOUNT_MISMATCH%', sqlerrm);
  end;
end $$;
reset role;

do $$
declare v_status text;
begin
  select status into v_status from public.payment_transactions
  where id = (select v from fx where k = 'payment_mismatch');
  insert into test_results(name, ok, detail)
  values ('rejected payments remain PENDING', v_status = 'PENDING', coalesce(v_status, 'null'));
end $$;

select name, ok, detail from test_results order by seq;

rollback;
