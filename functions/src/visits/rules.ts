/**
 * Server copy of the configurable escalation rule (mirrors the app's
 * ClinicalRules). Thresholds come from environment config and must be reviewed
 * by qualified clinicians before any real deployment. Flags only — never a
 * diagnosis.
 */
export const HIGH_BP_SYSTOLIC = Number(process.env.HIGH_BP_SYSTOLIC ?? 140);
export const HIGH_BP_DIASTOLIC = Number(process.env.HIGH_BP_DIASTOLIC ?? 90);

export interface BpFields {
  bp_systolic?: number | null;
  bp_diastolic?: number | null;
  pregnancy_month?: number | null;
}

export function riskReasons(v: BpFields): string[] {
  const s = v.bp_systolic ?? null;
  const d = v.bp_diastolic ?? null;
  if ((s !== null && s >= HIGH_BP_SYSTOLIC) || (d !== null && d >= HIGH_BP_DIASTOLIC)) {
    const month = v.pregnancy_month ? ` — pregnancy month ${v.pregnancy_month}` : "";
    return [`BP ${s ?? "?"}/${d ?? "?"} (≥${HIGH_BP_SYSTOLIC}/${HIGH_BP_DIASTOLIC})${month}`];
  }
  return [];
}
