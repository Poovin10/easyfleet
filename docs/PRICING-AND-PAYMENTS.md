# EasyFleet pricing and payment security

This document describes the additive SQL layer introduced by:

- `supabase/migrations/20261129000100_admin_subscription_pricing.sql`
- `supabase/migrations/20261129000200_payment_request_approval.sql`

Rollback: `supabase/rollback/20261129_admin_pricing_payment_rollback.sql`
Tests: `supabase/tests/production_hardening_backend_tests.sql`
Webhook: `supabase/functions/subscription-payment-webhook/index.ts`

No live Supabase project was contacted while producing these files, no
service-role credentials were used, and no credentials are committed anywhere.
Both migrations are additive and reversible.

## Money rules

- Money is stored as **integer minor units** (`amount_minor bigint`) plus an
  ISO 4217 currency code. Initially **INR only**; INR has two decimal places,
  so ₹1,750 is `175000`.
- A client **never sends an amount**. Prices come exclusively from the
  append-only price history. `subscription_plans.price_inr` is legacy metadata
  and is never read when creating or capturing a payment.
- Every mutation carries an idempotency key. Replays return the original row
  and perform no second side effect.
- Subscription payments are stateful: `PENDING -> CAPTURED` (or `FAILED`), and
  only the first `PENDING -> CAPTURED` transition extends a subscription.

## Data model

### New tables

| Table | Purpose | Write access |
| --- | --- | --- |
| `public.platform_pricing_admins` | Server-managed roster of platform pricing administrators. | No authenticated write policies; owner (postgres) or service_role only. |
| `public.subscription_price_history` | Append-only price versions: `id`, `plan_id`, `amount_minor`, `currency`, `effective_from`, `previous_amount_minor`, `changed_by`, `changed_at`, `note`, `idempotency_key`. | No client writes; update/delete blocked by trigger. |
| `public.subscription_payment_captures` | Durable one-row-per-payment capture ledger (`payment_id` unique). Enforces capture exactly once. | Server only; no client writes. |
| `public.subscription_payment_webhook_events` | Durable webhook inbox with unique `event_id`, immutable payload hash, `PENDING`/`PROCESSED` status. | Server only; no client writes. |

All four tables have RLS enabled. Existing company-member policies are
untouched; additive select policies allow pricing admins to read the history,
capture ledger, webhook inbox and the payment list. No `USING (true)` policy is
introduced, and company roles (OWNER/ADMIN/DISPATCHER/etc.) are never treated
as platform pricing admins.

### Additive columns on `public.payment_transactions`

`amount_minor`, `price_currency`, `price_effective_from`, `price_change_id`,
`pricing_snapshot jsonb`. Existing rows are backfilled from `amount_inr` and
`currency` with `pricing_snapshot->>'source' = 'LEGACY_BACKFILL'`; no payment
row is deleted or otherwise rewritten. A trigger prevents any update to the
snapshot columns, while status/provider reference changes remain possible.
Indexes on `(status, created_at desc)` and
`(company_id, status, created_at desc)` were added.

### Price resolution

`easyfleet_get_subscription_pricing` (and the internal resolver) select the
history row with the greatest `effective_from <= now()` and expose the next
scheduled row separately. A scheduled future price never changes a payment
created before its effective date. At most one future-dated change may exist
per plan because history is immutable and cannot be edited in place.

## Function contracts (exact Flutter names)

| Function | Caller | Result |
| --- | --- | --- |
| `easyfleet_is_platform_pricing_admin()` | `authenticated`, `service_role` | `boolean`; true for service_role, pricing roster members, or server-managed `platform_staff` `SUPPORT_ADMIN`. |
| `easyfleet_get_subscription_pricing(p_plan_id text default 'TRANSPORTER_MONTHLY')` | `authenticated`, `service_role` | One row: `plan_id text, plan_name text, currency text, amount_minor bigint, amount text, effective_from timestamptz, duration_days integer, next_amount_minor bigint, next_currency text, next_effective_from timestamptz`. |
| `easyfleet_set_subscription_pricing(p_plan_id text, p_amount_minor bigint, p_currency text, p_effective_from timestamptz, p_idempotency_key uuid, p_note text default null)` | pricing admins / `service_role` | `uuid` history row id. Validates positive minor units, INR, non-null effective date, idempotency and future-date collisions; records previous amount, changed_by and timestamp. |
| `easyfleet_list_subscription_pricing_history(p_plan_id text default 'TRANSPORTER_MONTHLY', p_limit integer default 50)` | pricing admins / `service_role` | `id uuid, plan_id text, amount_minor bigint, currency text, effective_from timestamptz, previous_amount_minor bigint, changed_by uuid, changed_at timestamptz, note text`. |
| `easyfleet_request_subscription_payment(p_company_id uuid, p_plan_id text, p_method text, p_provider_reference text default null, p_notes text default null, p_idempotency_key uuid)` | `authenticated` active company OWNER/ADMIN | `uuid` payment id. Creates `PENDING` with the authoritative snapshot. No amount argument, no subscription change. Replay returns the same id. |
| `easyfleet_approve_subscription_payment(p_payment_id uuid, p_provider_reference text, p_expected_amount_minor bigint, p_currency text, p_idempotency_key uuid, p_notes text default null)` | pricing admins / `service_role` | `uuid` subscription id. Verifies snapshot amount/currency, provider reference and payment identity; captures once and extends only on first capture. |
| `easyfleet_capture_subscription_payment_webhook(p_event_id text, p_payment_id uuid, p_amount_minor bigint, p_currency text, p_company_id uuid, p_provider_reference text, p_payload_hash text)` | **`service_role` only** | `uuid` subscription id. Durable event inbox, replay-safe, same capture logic as admin approval. Execute revoked from `public`, `anon` and `authenticated`. |
| `easyfleet_list_admin_payments(p_status text default null, p_limit integer default 50)` | pricing admins / `service_role` | `id uuid, company_id uuid, company_name text, purpose text, amount_minor bigint, currency text, method text, provider_reference text, status text, created_at timestamptz, recorded_by uuid`. |

Note on the request signature: PostgreSQL requires trailing parameters to have
defaults, so `p_idempotency_key` is declared with `default null` but is still
validated as required. The function identity and argument order are unchanged.

The old client-callable
`easyfleet_pay_subscription(uuid, text, text, uuid, text, text)` is **not
dropped**. Its `execute` privilege was revoked from `public`, `anon` and
`authenticated` so a client can no longer activate a subscription directly; it
is retained for service/rollback use and the rollback script re-grants it to
`authenticated`.

## State machine

```
(no payment) --request--> PENDING --admin approval / verified webhook--> CAPTURED
                            |
                            +-- declined / cancelled -----------------> FAILED
                            +-- refunded (existing status) -----------> REFUNDED
```

- `PENDING` rows never touch `company_subscriptions`.
- `easyfleet_capture_subscription_payment` performs one guarded
  `UPDATE ... WHERE status = 'PENDING'`; the unique payment id in
  `subscription_payment_captures` is the second barrier against double capture.
- Extension uses `greatest(now(), existing valid_until) + plan duration_days`.
  The captured payment's `subscription_id` is linked to the row it purchased,
  preserving the existing renewal/reporting convention. Existing paid periods
  keep their original start, price snapshot and length; a new/renewal period
  uses the price snapshotted at request time. A later price change never
  rewrites a captured payment or an already paid period.
- Replayed approvals/webhooks return the original subscription id without a
  second extension. A different idempotency key for the same payment is
  rejected as `CAPTURE_MISMATCH`.

## External owner steps (not performed here)

1. Apply the two migrations in order with the normal migration pipeline, then
   run `notify pgrst, 'reload schema';` (already included in both files).
2. Enroll the **first pricing admin** out of band, as the platform owner or
   with service_role — never from the Flutter client:

   ```sql
   insert into public.platform_pricing_admins (user_id, note)
   values ('<auth-user-uuid>', 'First pricing admin');
   ```

   Existing server-managed `platform_staff` rows with
   `staff_role = 'SUPPORT_ADMIN'` are also accepted by the authorization
   predicate. Company roles are never accepted.
3. Deploy the Edge Function:

   ```sh
   supabase functions deploy subscription-payment-webhook
   ```

4. Set Edge Function secrets (values come from the owner's secret manager,
   never from this repository):

   ```sh
   supabase secrets set RAZORPAY_WEBHOOK_SECRET=... SUPABASE_URL=... SERVICE_ROLE_KEY=...
   ```

5. Configure Razorpay to send `payment.captured` to the function with the
   `x-razorpay-event-id` header, and include these notes on the payment:
   `easyfleet_payment_id` (application payment UUID) and
   `easyfleet_company_id` (company UUID). Raw body must be left untouched so
   the HMAC verifies.

### Webhook verification

The function verifies `x-razorpay-signature` as a hex HMAC-SHA-256 of the raw
body with `RAZORPAY_WEBHOOK_SECRET`, using a constant-time comparison. It
fails closed (503) if any secret/config is missing, returns 400 for missing or
bad signatures and unexpected event shapes, parses only `payment.captured`
with integer minor amount/INR and the two required UUID notes, stores a SHA-256
payload hash, and calls the service_role-only capture RPC. It returns 200 only
after that RPC returns successfully; storage/RPC failures return 503 so the
processor retries. No raw secret, card data or simulated gateway message is
logged or returned.

## Testing status

`supabase/tests/production_hardening_backend_tests.sql` follows the existing
`begin` / temp `test_results` / `rollback` pattern and asserts: admin price
set, history and immutability; ordinary owner/admin/member denial; PENDING
request with authoritative snapshot and no subscription change; client denial
on the old activation RPC; exactly-once admin capture and duplicate approval;
webhook replay idempotency and authenticated denial; renewal at the requested
snapshot price with no retroactive repricing; and amount/currency/company
mismatch rejection.

**These tests have not been executed here.** Execution requires a local
Supabase/Postgres database with both migrations applied; no local DB was
available and the live project was not touched.

## Rollback notes

The rollback script aborts if the pricing roster, capture ledger or webhook
inbox contains rows, if price history contains anything other than the
migration-generated backfill, or if any payment has a `PRICING_HISTORY`
snapshot (the marker written only by the new request RPC). Legacy `PENDING`
rows with `LEGACY_BACKFILL` and the seeded price backfill do not block it.
It never deletes business data. Export first if rollback is required after
real usage. It drops only the objects added by these migrations, removes the
additive columns and policies, and restores the original grant state of the
legacy activation RPC (`authenticated` yes, `service_role` no). Remove or
disable the webhook deployment before rolling back the SQL.
