import { FieldValue } from "firebase-admin/firestore";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { logger } from "firebase-functions/v2";

import { db, REGION } from "../common/admin";
import { riskReasons } from "./rules";

/**
 * Defence in depth for the Follow-up Guardian: if a confirmed visit is
 * high-risk by the server rule but arrived without a follow-up (old client,
 * edited payload), create the follow-up + alert here. Deterministic ids make
 * this idempotent across function retries.
 */
export const onVisitCreated = onDocumentCreated({ document: "visits/{visitId}", region: REGION }, async (event) => {
  const v = event.data?.data();
  if (!v || v.confirmed !== true) return;
  const reasons = riskReasons(v);
  if (reasons.length === 0 || v.followup_id) return;

  const visitId = event.params.visitId;
  const fuId = `srv_${visitId}`;
  const now = new Date().toISOString();
  const fuRef = db.collection("followups").doc(fuId);
  await db.runTransaction(async (tx) => {
    if ((await tx.get(fuRef)).exists) return;
    tx.set(fuRef, {
      id: fuId,
      visit_id: visitId,
      beneficiary_id: v.beneficiary_id,
      beneficiary_name: v.beneficiary_name,
      ward: v.ward,
      asha_id: v.asha_id,
      village_id: v.village_id,
      reason: reasons.join("; "),
      status: "awaitingReview",
      created_at: now,
      updated_at: now,
      events: [
        { id: `${fuId}_e1`, at: now, by: "server", by_role: "system", status: "awaitingReview", note: "Created by server rule" },
      ],
      version: 1,
      sync_status: "synced",
      server_updated_at: FieldValue.serverTimestamp(),
    });
    tx.set(db.collection("alerts").doc(`srv_${visitId}`), {
      id: `srv_${visitId}`,
      followup_id: fuId,
      visit_id: visitId,
      beneficiary_id: v.beneficiary_id,
      asha_id: v.asha_id,
      village_id: v.village_id,
      type: "high_bp",
      message: `${v.beneficiary_name} (ward ${v.ward}): ${reasons.join("; ")}`,
      created_at: now,
      delivery_status: "pending",
      attempts: 0,
      sync_status: "synced",
    });
    tx.update(event.data!.ref, { followup_id: fuId, risk_status: "high", high_risk: true, risk_reasons: reasons });
  });
  logger.info("server-side follow-up created", { visitId });
});
