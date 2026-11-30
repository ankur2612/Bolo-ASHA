import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";

import { db, REGION } from "../common/admin";
import { deliverAlert, MAX_ATTEMPTS } from "../notifications/send";

/** New alert (from a synced high-risk visit) -> notify the assigned ANMs. */
export const onAlertCreated = onDocumentCreated({ document: "alerts/{alertId}", region: REGION }, async (event) => {
  await deliverAlert(event.params.alertId);
});

/** Safe, bounded retry of pending/failed deliveries. */
export const retryPendingAlerts = onSchedule({ schedule: "every 15 minutes", region: REGION }, async () => {
  const snap = await db
    .collection("alerts")
    .where("delivery_status", "in", ["pending", "failed"])
    .where("attempts", "<", MAX_ATTEMPTS)
    .limit(100)
    .get();
  for (const d of snap.docs) await deliverAlert(d.id);
});

/** Follow-up Guardian: flag open follow-ups whose date has passed so the ASHA
 *  and ANM are reminded until the case is resolved. */
export const flagOverdueFollowups = onSchedule(
  { schedule: "every day 07:00", timeZone: "Asia/Kolkata", region: REGION },
  async () => {
    const now = new Date().toISOString();
    const snap = await db
      .collection("followups")
      .where("status", "in", ["newCase", "awaitingReview", "acknowledged", "scheduled"])
      .where("scheduled_date", "<", now)
      .limit(500)
      .get();
    if (snap.empty) return;
    const batch = db.batch();
    snap.docs.forEach((d) => batch.update(d.ref, { overdue: true, overdue_flagged_at: now }));
    await batch.commit();
  },
);
