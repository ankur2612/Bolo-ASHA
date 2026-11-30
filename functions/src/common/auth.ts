import { CallableRequest, HttpsError } from "firebase-functions/v2/https";

export type Role = "asha" | "anm" | "admin";

/** Requires a signed-in caller whose custom claim `role` is one of `roles`. */
export function requireRole(req: CallableRequest<unknown>, ...roles: Role[]): { uid: string; role: Role } {
  const auth = req.auth;
  if (!auth) throw new HttpsError("unauthenticated", "Sign in first.");
  const role = auth.token.role as Role | undefined;
  if (!role || !roles.includes(role)) {
    throw new HttpsError("permission-denied", "This account is not allowed to call this function.");
  }
  return { uid: auth.uid, role };
}

/** Shared options for every callable: App Check enforced, Mumbai region. */
export const callableOpts = {
  region: process.env.FUNCTIONS_REGION ?? "asia-south1",
  enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== "true",
  cors: true,
} as const;
