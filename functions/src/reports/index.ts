import { onSchedule } from "firebase-functions/v2/scheduler";

import { db, REGION } from "../common/admin";

const CODE_BY_TYPE: Record<string, string> = {
  pregnancy: "anc_followup",
  newborn: "newborn_visit",
  tb: "tb_followup",
  vaccination: "vaccination_activity",
};

/** Previous calendar month as yyyy-MM plus ISO bounds. */
export function previousMonth(d = new Date()): { key: string; start: string; end: string } {
  const start = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() - 1, 1));
  const end = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), 1));
  const key = `${start.getUTCFullYear()}-${String(start.getUTCMonth() + 1).padStart(2, "0")}`;
  return { key, start: start.toISOString(), end: end.toISOString() };
}

/**
 * Monthly activity report per ASHA ("Meri Mehnat"): activity code -> count,
 * structured for future mapping to official incentive-eligibility rules.
 * Deliberately calculates NO payment amounts.
 */
export const monthlyActivityReports = onSchedule(
  { schedule: "0 6 1 * *", timeZone: "Asia/Kolkata", region: REGION },
  async () => {
    const { key, start, end } = previousMonth();
    const visits = await db
      .collection("visits")
      .where("visited_at", ">=", start)
      .where("visited_at", "<", end)
      .get();
    const byAsha = new Map<string, { counts: Record<string, number>; ids: string[] }>();
    for (const d of visits.docs) {
      const v = d.data();
      if (v.confirmed !== true) continue;
      const r = byAsha.get(v.asha_id) ?? { counts: { household_visit: 0, high_risk_identified: 0 }, ids: [] };
      r.counts.household_visit += 1;
      const code = CODE_BY_TYPE[v.visit_type as string];
      if (code) r.counts[code] = (r.counts[code] ?? 0) + 1;
      if (v.high_risk) r.counts.high_risk_identified += 1;
      r.ids.push(d.id);
      byAsha.set(v.asha_id, r);
    }
    const batch = db.batch();
    for (const [ashaId, r] of byAsha) {
      const id = `${ashaId}_${key}`;
      batch.set(db.collection("activity_reports").doc(id), {
        id,
        asha_id: ashaId,
        month: key,
        generated_at: new Date().toISOString(),
        counts: r.counts,
        visit_ids: r.ids,
        schema_version: 1,
        incentive_mapping: "not_applied",
        source: "server_monthly_job",
      });
    }
    await batch.commit();
  },
);
