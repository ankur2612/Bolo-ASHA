import { test } from "node:test";
import assert from "node:assert/strict";

import { keepOnlySpokenNumbers, VisitExtraction } from "../src/extraction/schema";
import { riskReasons } from "../src/visits/rules";
import { previousMonth } from "../src/reports";

test("risk rule: 140 OR 90 flags, 120/80 does not", () => {
  assert.equal(riskReasons({ bp_systolic: 150, bp_diastolic: 100 }).length, 1);
  assert.equal(riskReasons({ bp_systolic: 130, bp_diastolic: 90 }).length, 1);
  assert.equal(riskReasons({ bp_systolic: 120, bp_diastolic: 80 }).length, 0);
  assert.equal(riskReasons({}).length, 0);
});

test("extraction guard drops numbers absent from the transcript", () => {
  const x = VisitExtraction.parse({
    beneficiary_name: "Rekha Devi",
    husband_name: null,
    ward: 4,
    visit_type: "pregnancy",
    pregnancy_month: 9,
    bp_systolic: 150,
    bp_diastolic: 100,
    weight_kg: 55, // hallucinated: not spoken
    medicines_given: [],
    next_visit_date: null,
    notes: "",
  });
  const g = keepOnlySpokenNumbers(x, "Rekha Devi ward 4, 9 mahine, BP 150 by 100");
  assert.equal(g.weight_kg, null);
  assert.equal(g.bp_systolic, 150);
  assert.equal(g.ward, 4);
});

test("previous month bounds", () => {
  const p = previousMonth(new Date(Date.UTC(2026, 0, 15)));
  assert.equal(p.key, "2025-12");
});
