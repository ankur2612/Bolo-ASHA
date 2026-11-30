import { z } from "zod";

/** Structured visit record extracted from one ASHA utterance. Every
 *  measurement is nullable: missing means "not said", never guessed. */
export const VisitExtraction = z.object({
  beneficiary_name: z.string().nullable(),
  husband_name: z.string().nullable(),
  ward: z.number().int().nullable(),
  visit_type: z.enum(["pregnancy", "newborn", "tb", "vaccination", "general"]).nullable(),
  pregnancy_month: z.number().int().nullable(),
  bp_systolic: z.number().int().nullable(),
  bp_diastolic: z.number().int().nullable(),
  weight_kg: z.number().nullable(),
  medicines_given: z.array(z.string()),
  next_visit_date: z.string().nullable().describe("ISO date YYYY-MM-DD, only if a date was spoken"),
  notes: z.string(),
});
export type VisitExtraction = z.infer<typeof VisitExtraction>;

/**
 * Anti-hallucination guard. Numbers can be spoken as words ("baavan"), so if
 * the transcript has no digits we rely on the schema-checked output; if it
 * has digits, every numeric field must equal one of them or it is dropped.
 * (The app applies the same guard again, then asks the ASHA to confirm.)
 */
export function keepOnlySpokenNumbers(x: VisitExtraction, transcript: string): VisitExtraction {
  const digits = new Set((transcript.match(/\d+(?:\.\d+)?/g) ?? []).map(Number));
  if (digits.size === 0) return x;
  const ok = (n: number | null) => (n === null || digits.has(n) ? n : null);
  return {
    ...x,
    ward: ok(x.ward),
    pregnancy_month: ok(x.pregnancy_month),
    bp_systolic: ok(x.bp_systolic),
    bp_diastolic: ok(x.bp_diastolic),
    weight_kg: ok(x.weight_kg),
  };
}
