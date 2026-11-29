-- EasyFleet rollback: administrator-controlled pricing + payment approval.
-- Reverses ONLY objects added by 20261129000100 and 20261129000200.
--
-- Safety:
--   * Aborts if any new table contains non-backfill rows, or if any payment
--     row belongs to the new flow. The migration-generated price backfill is
--     allowed so a pristine deployment can still be rolled back. Export any
--     other rows first; this script never deletes data.
--   * No pre-existing table, function, policy, grant or row is dropped here
--     except the additive columns explicitly added by those migrations.
--   * The legacy easyfleet_pay_subscription function is NOT dropped; its
--     authenticated execute privilege is restored at the end.
--   * Remove the subscription-payment-webhook Edge Function deployment
--     separately (or leave it disabled) before running this script.
--
-- Run inside a maintenance window after clients have stopped calling the new
-- RPCs. Rollback is a transaction: an abort leaves everything untouched.

begin;

-- 1. Data guard: preserve all production/new business data.
do $do$
declare
  v_count bigint;
begin
  -- Roster enrollment is an external owner step: any row is real data.
  select count(*) into v_count from public.platform_pricing_admins;
  if v_count > 0 then
    raise exception 'Rollback aborted: platform_pricing_admins contains % row(s). Export them first.', v_count;
  end if;

  -- The migration seeds one row per legacy INR plan. Anything else was
  -- written by a pricing admin and must be preserved.
  select count(*) into v_count
  from public.subscription_price_history
  where note is distinct from 'Backfill from legacy subscription_plans.price_inr'
     or changed_by is not null;
  if v_count > 0 then
    raise exception 'Rollback aborted: subscription_price_history contains % non-backfill row(s). Export them first.', v_count;
  end if;

  select count(*) into v_count from public.subscription_payment_captures;
  if v_count > 0 then
    raise exception 'Rollback aborted: subscription_payment_captures contains % row(s). Export them first.', v_count;
  end if;

  select count(*) into v_count from public.subscription_payment_webhook_events;
  if v_count > 0 then
    raise exception 'Rollback aborted: subscription_payment_webhook_events contains % row(s). Export them first.', v_count;
  end if;

  -- Only rows written by the new request RPC have PRICING_HISTORY snapshots;
  -- legacy PENDING rows keep LEGACY_BACKFILL and must not block rollback.
  if exists (
    select 1
    from public.payment_transactions
    where coalesce(pricing_snapshot ->> 'source', '') = 'PRICING_HISTORY'
  ) then
    raise exception 'Rollback aborted: new-flow payment rows exist. Export them first.';
  end if;
end
$do$;

-- 2. Additive policies (drop before the functions they reference).
drop policy if exists payment_transactions_pricing_admin_select on public.payment_transactions;
drop policy if exists subscription_price_history_admin_select on public.subscription_price_history;
drop policy if exists platform_pricing_admins_select_self on public.platform_pricing_admins;
drop policy if exists subscription_payment_captures_admin_select on public.subscription_payment_captures;
drop policy if exists subscription_payment_webhook_events_admin_select on public.subscription_payment_webhook_events;

-- 3. Additive triggers.
drop trigger if exists payment_transactions_price_snapshot_immutable on public.payment_transactions;
drop trigger if exists subscription_price_history_immutable on public.subscription_price_history;

-- 4. Additive indexes on pre-existing tables.
drop index if exists public.payment_transactions_status_created_idx;
drop index if exists public.payment_transactions_company_status_created_idx;

-- 5. Functions added by these migrations (new names only).
drop function if exists public.easyfleet_capture_subscription_payment_webhook(text, uuid, bigint, text, uuid, text, text);
drop function if exists public.easyfleet_approve_subscription_payment(uuid, text, bigint, text, uuid, text);
drop function if exists public.easyfleet_request_subscription_payment(uuid, text, text, text, text, uuid);
drop function if exists public.easyfleet_list_admin_payments(text, integer);
drop function if exists public.easyfleet_capture_subscription_payment(uuid, text, bigint, text, uuid, text, uuid, text);
drop function if exists public.easyfleet_list_subscription_pricing_history(text, integer);
drop function if exists public.easyfleet_set_subscription_pricing(text, bigint, text, timestamptz, uuid, text);
drop function if exists public.easyfleet_get_subscription_pricing(text);
drop function if exists public.easyfleet_resolve_subscription_price(text);
drop function if exists public.easyfleet_protect_payment_price_snapshot();
drop function if exists public.easyfleet_prevent_subscription_price_mutation();
drop function if exists public.easyfleet_is_platform_pricing_admin();
drop function if exists public.easyfleet_subscription_uuid(text);

-- 6. Additive columns on payment_transactions (guard above proves no new-flow
--    data is present; the LEGACY_BACKFILL values are derived from amount_inr).
alter table public.payment_transactions drop column if exists pricing_snapshot;
alter table public.payment_transactions drop column if exists price_change_id;
alter table public.payment_transactions drop column if exists price_effective_from;
alter table public.payment_transactions drop column if exists price_currency;
alter table public.payment_transactions drop column if exists amount_minor;

-- 7. New tables (guard above proves they are empty).
drop table if exists public.subscription_payment_webhook_events;
drop table if exists public.subscription_payment_captures;
drop table if exists public.subscription_price_history;
drop table if exists public.platform_pricing_admins;

-- 8. Restore the original grant state of the legacy activation RPC. The
--    function body itself is untouched; only execute privileges were changed.
revoke execute on function public.easyfleet_pay_subscription(uuid, text, text, uuid, text, text)
  from service_role;
grant execute on function public.easyfleet_pay_subscription(uuid, text, text, uuid, text, text)
  to authenticated;

notify pgrst, 'reload schema';

commit;
