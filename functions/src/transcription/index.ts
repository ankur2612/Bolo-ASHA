import { defineSecret, defineString } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";

import { callableOpts, requireRole } from "../common/auth";

// Secrets live in Google Secret Manager — never in the app or the repo.
const WISPR_FLOW_API_KEY = defineSecret("WISPR_FLOW_API_KEY");
const WHISPER_API_KEY = defineSecret("WHISPER_API_KEY");
/** Any OpenAI-Whisper-compatible endpoint (OpenAI, or a self-hosted server). */
const WHISPER_API_URL = defineString("WHISPER_API_URL", {
  default: "https://api.openai.com/v1/audio/transcriptions",
});
const WHISPER_MODEL = defineString("WHISPER_MODEL", { default: "whisper-1" });

const WISPR_TOKEN_URL = "https://platform-api.wisprflow.ai/api/v1/dash/generate_access_token";
const TOKEN_TTL_SECS = 300;

/**
 * Wispr Flow client token (documented: POST /generate_access_token with the org
 * key as `Authorization: Bearer fl-...`). Returns a short-lived JWT so the app
 * can call Wispr's /client_api directly while the org key stays server-side.
 */
export const wisprClientToken = onCall({ ...callableOpts, secrets: [WISPR_FLOW_API_KEY] }, async (req) => {
  const { uid } = requireRole(req, "asha", "anm");
  const res = await fetch(WISPR_TOKEN_URL, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${WISPR_FLOW_API_KEY.value()}`,
      "Content-Type": "application/json",
    },
    // client_id is the opaque Firebase uid — no names or health data.
    body: JSON.stringify({ client_id: uid, duration_secs: TOKEN_TTL_SECS }),
  });
  if (!res.ok) {
    logger.warn("wispr token request failed", { status: res.status });
    throw new HttpsError("unavailable", "Speech service token unavailable.");
  }
  const j = (await res.json()) as { access_token?: string; expires_in?: number };
  if (!j.access_token) throw new HttpsError("internal", "Malformed token response.");
  return { access_token: j.access_token, expires_in: j.expires_in ?? TOKEN_TTL_SECS };
});

const MAX_AUDIO_BYTES = 8 * 1024 * 1024;

/**
 * Whisper-compatible transcription proxy. Audio is processed in memory and
 * never written to storage or logs.
 */
export const transcribe = onCall(
  { ...callableOpts, secrets: [WHISPER_API_KEY], memory: "512MiB", timeoutSeconds: 60 },
  async (req) => {
    requireRole(req, "asha");
    const data = req.data as { audioBase64?: string; mimeType?: string; language?: string };
    if (!data?.audioBase64) throw new HttpsError("invalid-argument", "audioBase64 required");
    const bytes = Buffer.from(data.audioBase64, "base64");
    if (bytes.length > MAX_AUDIO_BYTES) throw new HttpsError("invalid-argument", "Audio too large");
    const lang = ["hi", "kn", "mr"].includes(data.language ?? "") ? data.language! : "hi";
    const mime = data.mimeType === "audio/webm" ? "audio/webm" : "audio/mp4";

    const form = new FormData();
    form.append("file", new Blob([bytes], { type: mime }), mime === "audio/webm" ? "visit.webm" : "visit.m4a");
    form.append("model", WHISPER_MODEL.value());
    form.append("language", lang);
    form.append("response_format", "json");

    const res = await fetch(WHISPER_API_URL.value(), {
      method: "POST",
      headers: { Authorization: `Bearer ${WHISPER_API_KEY.value()}` },
      body: form,
    });
    if (!res.ok) {
      logger.warn("whisper request failed", { status: res.status });
      throw new HttpsError("unavailable", "Transcription service unavailable.");
    }
    const j = (await res.json()) as { text?: string };
    return { text: (j.text ?? "").trim(), language: lang };
  },
);
