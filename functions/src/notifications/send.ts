import { getMessaging } from "firebase-admin/messaging";
import { FieldValue } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";

import { db } from "../common/admin";

export const MAX_ATTEMPTS = 5;

/**
 * Sends an alert to the ANMs assigned to the alert's ASHA and records the
 * outcome truthfully: "delivered" only when FCM accepted at least one
 * message, otherwise "failed" (retried by the scheduler). Never faked.
 */
export async function deliverAlert(alertId: string): Promise<void> {
  const ref = db.collection("alerts").doc(alertId);
  const a = (await ref.get()).data();
  if (!a || a.delivery_status === "delivered" || (a.attempts ?? 0) >= MAX_ATTEMPTS) return;

  const anms = await db
    .collection("users")
    .where("role", "==", "anm")
    .where("assigned_asha_ids", "array-contains", a.asha_id)
    .get();
  const tokens = anms.docs.flatMap((d) => (d.get("fcm_tokens") as string[] | undefined) ?? []);

  let status: "delivered" | "failed" = "failed";
  let lastError: string | null = tokens.length === 0 ? "no_registered_devices" : null;
  if (tokens.length > 0) {
    const res = await getMessaging().sendEachForMulticast({
      tokens,
      // No names or health values in the push payload — the ANM opens the dashboard.
      notification: { title: "Bolo ASHA: review needed", body: "A high-risk visit needs ANM review." },
      data: { type: "alert", alert_id: alertId, followup_id: String(a.followup_id ?? "") },
      android: { priority: "high" },
    });
    if (res.successCount > 0) status = "delivered";
    else lastError = res.responses.find((r) => r.error)?.error?.code ?? "send_failed";
  }
  await ref.update({
    delivery_status: status,
    attempts: FieldValue.increment(1),
    last_attempt_at: new Date().toISOString(),
    last_error: lastError,
  });
  logger.info("alert delivery attempt", { alertId, status, devices: tokens.length });
}
