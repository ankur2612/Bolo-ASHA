import Anthropic from "@anthropic-ai/sdk";
import { zodOutputFormat } from "@anthropic-ai/sdk/helpers/zod";
import { defineSecret } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";

import { callableOpts, requireRole } from "../common/auth";
import { keepOnlySpokenNumbers, VisitExtraction } from "./schema";

const ANTHROPIC_API_KEY = defineSecret("ANTHROPIC_API_KEY");

const SYSTEM = [
  "You convert an ASHA (community health worker) field-visit utterance into a structured record.",
  "The utterance may be Hindi, Marathi or Kannada, romanised or in native script, possibly mixed with English,",
  "and may come from noisy speech recognition.",
  "Rules:",
  "- Record only what was explicitly said. Any value not stated is null (or [] / empty string for lists and notes).",
  "  Never estimate, infer or correct a measurement.",
  "- Convert spoken numbers to digits (chhe -> 6, one thirty -> 130, saadhe baavan -> 52.5).",
  "- BP 130 by 90 means systolic 130, diastolic 90.",
  "- medicines_given uses short English names, e.g. iron tablets, calcium tablets, folic acid, TB medicines (DOTS), ORS.",
  "  A medicine said to be NOT given is excluded.",
  "- next_visit_date: only if a date was spoken; resolve a bare day-of-month to the next such date after TODAY.",
  "- notes: symptoms or remarks mentioned, in short English. Do not diagnose or advise.",
].join("\n");

/**
 * Secure LLM extraction. The Anthropic key exists only here (Secret Manager).
 * The client also runs offline rules and accepts these values only after its
 * own validation; the ASHA must still confirm every field before saving.
 */
export const extractVisit = onCall(
  { ...callableOpts, secrets: [ANTHROPIC_API_KEY], timeoutSeconds: 30, memory: "512MiB" },
  async (req) => {
    requireRole(req, "asha");
    const data = req.data as { transcript?: string; language?: string };
    const transcript = (data?.transcript ?? "").trim();
    if (!transcript || transcript.length > 2000) {
      throw new HttpsError("invalid-argument", "transcript must be 1-2000 characters");
    }
    const today = new Date().toISOString().slice(0, 10);
    const client = new Anthropic({ apiKey: ANTHROPIC_API_KEY.value() });

    const response = await client.beta.messages.create({
      model: "claude-opus-5-5",
      max_tokens: 2000,
      // Server-side refusal fallback (routes a declined request to the
      // recommended fallback model inside the same call).
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      // Short, well-specified extraction: low effort keeps latency down.
      output_config: { effort: "low", format: zodOutputFormat(VisitExtraction) },
      system: SYSTEM,
      messages: [
        {
          role: "user",
          content: `TODAY: ${today}\nLANGUAGE HINT: ${data.language ?? "hi"}\nUTTERANCE:\n${transcript}`,
        },
      ],
    });

    if (response.stop_reason === "refusal") {
      logger.warn("extraction refused", { category: response.stop_details?.category ?? null });
      throw new HttpsError("failed-precondition", "Could not extract; use on-device rules.");
    }
    const text = response.content.flatMap((b) => (b.type === "text" ? [b.text] : [])).join("");
    let parsed: unknown;
    try {
      parsed = JSON.parse(text);
    } catch {
      throw new HttpsError("internal", "Malformed extraction output.");
    }
    const result = VisitExtraction.safeParse(parsed);
    if (!result.success) throw new HttpsError("internal", "Extraction failed validation.");
    // Health data: log coarse metadata only, never the transcript.
    logger.info("extraction ok", { stop_reason: response.stop_reason, model: response.model });
    return keepOnlySpokenNumbers(result.data, transcript);
  },
);
