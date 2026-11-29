// EasyFleet subscription payment webhook (Razorpay style).
//
// Security contract:
//   * HMAC SHA-256 over the RAW request body using RAZORPAY_WEBHOOK_SECRET.
//   * Fail closed when any required secret/config is missing.
//   * No card data, no hard-coded credentials, no simulated success.
//   * The service_role-only capture RPC durably accepts the event before 200.
//   * Signature failures are 400; storage/capture failures are 503.
//
// Required Edge Function secrets (never committed to the repository):
//   RAZORPAY_WEBHOOK_SECRET, SUPABASE_URL, SERVICE_ROLE_KEY

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const encoder = new TextEncoder();
const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const EVENT_ID_RE = /^[A-Za-z0-9_.:-]{1,128}$/;

function jsonResponse(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function toHex(buffer: ArrayBuffer): string {
  return Array.from(new Uint8Array(buffer))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

function hexToBytes(value: string): Uint8Array | null {
  if (!/^[0-9a-f]{64}$/i.test(value)) return null;
  const bytes = new Uint8Array(32);
  for (let i = 0; i < bytes.length; i += 1) {
    bytes[i] = Number.parseInt(value.slice(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

// Constant-time comparison for equal-length signature bytes.
function signatureMatches(expected: Uint8Array, provided: Uint8Array): boolean {
  if (expected.length !== provided.length) return false;
  let diff = 0;
  for (let i = 0; i < expected.length; i += 1) {
    diff |= expected[i] ^ provided[i];
  }
  return diff === 0;
}

// Permanent payload/identity errors must not be retried forever by Razorpay.
// Transient storage/RPC failures fall through to 503 so the PSP retries.
function isPermanentCaptureError(message: string): boolean {
  return [
    "SERVICE_ROLE_REQUIRED",
    "WEBHOOK_EVENT_ID_REQUIRED",
    "WEBHOOK_IDENTITY_REQUIRED",
    "PAYLOAD_HASH_INVALID",
    "PAYMENT_AND_IDEMPOTENCY_KEY_REQUIRED",
    "PROVIDER_REFERENCE_REQUIRED",
    "AMOUNT_MINOR_MUST_BE_POSITIVE",
    "UNSUPPORTED_CURRENCY",
    "PAYMENT_NOT_FOUND",
    "PAYMENT_ALREADY_CAPTURED_WITHOUT_CAPTURE_RECORD",
    "PAYMENT_NOT_CAPTURABLE",
    "NOT_A_SUBSCRIPTION_PAYMENT",
    "AMOUNT_MISMATCH",
    "CURRENCY_MISMATCH",
    "PROVIDER_REFERENCE_MISMATCH",
    "COMPANY_NOT_FOUND",
    "COMPANY_MISMATCH",
    "PAYMENT_SNAPSHOT_MISSING_PLAN",
    "UNKNOWN_SUBSCRIPTION_PLAN",
    "WEBHOOK_EVENT_MISMATCH",
    "PROCESSED_EVENT_WITHOUT_CAPTURE",
    "CAPTURE_MISMATCH",
  ].some((code) => message.includes(code));
}

interface ExpectedEvent {
  eventId: string;
  paymentId: string;
  companyId: string;
  amountMinor: number;
  currency: string;
  providerReference: string;
}

function parseExpectedEvent(body: unknown, eventId: string): ExpectedEvent | null {
  if (!isRecord(body)) return null;
  if (body.event !== "payment.captured") return null;

  const payload = body.payload;
  if (!isRecord(payload)) return null;
  const paymentWrapper = payload.payment;
  if (!isRecord(paymentWrapper)) return null;
  const payment = paymentWrapper.entity;
  if (!isRecord(payment)) return null;

  const notes = payment.notes;
  if (!isRecord(notes)) return null;

  const providerReference = payment.id;
  const companyId = notes.easyfleet_company_id;
  const easyfleetPaymentId = notes.easyfleet_payment_id;
  const amount = payment.amount;
  const currency = payment.currency;

  if (
    typeof providerReference !== "string" ||
    providerReference.length === 0 ||
    providerReference.length > 128
  ) {
    return null;
  }
  if (typeof companyId !== "string" || !UUID_RE.test(companyId)) return null;
  if (typeof easyfleetPaymentId !== "string" || !UUID_RE.test(easyfleetPaymentId)) {
    return null;
  }
  if (typeof amount !== "number" || !Number.isInteger(amount) || amount <= 0) {
    return null;
  }
  if (typeof currency !== "string") return null;

  const normalizedCurrency = currency.trim().toUpperCase();
  if (normalizedCurrency !== "INR") return null;

  return {
    eventId,
    paymentId: easyfleetPaymentId,
    companyId,
    amountMinor: amount,
    currency: normalizedCurrency,
    providerReference,
  };
}

Deno.serve(async (req: Request): Promise<Response> => {
  // Fail closed: configuration is server-side only and never logged.
  const secret = Deno.env.get("RAZORPAY_WEBHOOK_SECRET");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SERVICE_ROLE_KEY");
  if (!secret || !supabaseUrl || !serviceRoleKey) {
    console.error("subscription-payment-webhook: missing server configuration");
    return jsonResponse(503, { error: "webhook_not_configured" });
  }

  if (req.method !== "POST") {
    return jsonResponse(400, { error: "method_not_allowed" });
  }

  const signatureHeader = req.headers.get("x-razorpay-signature");
  if (!signatureHeader) {
    return jsonResponse(400, { error: "missing_signature" });
  }
  const providedSignature = hexToBytes(signatureHeader.trim());
  if (!providedSignature) {
    return jsonResponse(400, { error: "invalid_signature_format" });
  }

  const eventIdHeader = req.headers.get("x-razorpay-event-id")?.trim() ?? "";
  if (!EVENT_ID_RE.test(eventIdHeader)) {
    return jsonResponse(400, { error: "invalid_event_id" });
  }

  let rawBody: string;
  try {
    rawBody = await req.text();
  } catch {
    return jsonResponse(400, { error: "unreadable_body" });
  }

  try {
    const key = await crypto.subtle.importKey(
      "raw",
      encoder.encode(secret),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"],
    );
    const signature = new Uint8Array(
      await crypto.subtle.sign("HMAC", key, encoder.encode(rawBody)),
    );
    if (!signatureMatches(signature, providedSignature)) {
      return jsonResponse(400, { error: "invalid_signature" });
    }
  } catch {
    // A verification failure is never an acceptance.
    return jsonResponse(400, { error: "signature_verification_failed" });
  }

  let parsedBody: unknown;
  try {
    parsedBody = JSON.parse(rawBody);
  } catch {
    return jsonResponse(400, { error: "invalid_json" });
  }

  const event = parseExpectedEvent(parsedBody, eventIdHeader);
  if (!event) {
    return jsonResponse(400, { error: "unexpected_event_shape" });
  }

  let payloadHash: string;
  try {
    payloadHash = toHex(await crypto.subtle.digest("SHA-256", encoder.encode(rawBody)));
  } catch {
    return jsonResponse(503, { error: "hash_unavailable" });
  }

  // Service role is required by the SQL RPC; the client never sees this key.
  let supabase: ReturnType<typeof createClient>;
  try {
    supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
    });
  } catch {
    console.error("subscription-payment-webhook: client initialization failed");
    return jsonResponse(503, { error: "storage_unavailable" });
  }

  let data: unknown;
  let error: { message?: string; code?: string } | null;
  try {
    const result = await supabase.rpc("easyfleet_capture_subscription_payment_webhook", {
      p_event_id: event.eventId,
      p_payment_id: event.paymentId,
      p_amount_minor: event.amountMinor,
      p_currency: event.currency,
      p_company_id: event.companyId,
      p_provider_reference: event.providerReference,
      p_payload_hash: payloadHash,
    });
    data = result.data;
    error = result.error;
  } catch (rpcError) {
    const message = rpcError instanceof Error ? rpcError.message : "rpc_failed";
    console.error("subscription-payment-webhook: rpc exception", {
      event_id: event.eventId,
      code: isPermanentCaptureError(message) ? "permanent_rejection" : "transient",
    });
    return jsonResponse(
      isPermanentCaptureError(message) ? 400 : 503,
      { error: "capture_failed" },
    );
  }

  if (error) {
    const message = error.message ?? "rpc_error";
    console.error("subscription-payment-webhook: rpc error", {
      event_id: event.eventId,
      code: error.code ?? null,
      classification: isPermanentCaptureError(message) ? "permanent_rejection" : "transient",
    });
    return jsonResponse(
      isPermanentCaptureError(message) ? 400 : 503,
      { error: "capture_failed" },
    );
  }

  if (typeof data !== "string") {
    console.error("subscription-payment-webhook: invalid rpc result", {
      event_id: event.eventId,
    });
    return jsonResponse(503, { error: "invalid_capture_response" });
  }

  // 200 only after the durable capture transaction committed.
  return jsonResponse(200, {
    received: true,
    event_id: event.eventId,
    subscription_id: data,
  });
});
