/**
 * Seeds the Firebase DEVELOPMENT project (or the local emulators) with the
 * synthetic Rampur demo data and creates the demo accounts with role claims.
 *
 *   # emulators (recommended):
 *   FIRESTORE_EMULATOR_HOST=localhost:8080 FIREBASE_AUTH_EMULATOR_HOST=localhost:9099 \
 *   GCLOUD_PROJECT=demo-bolo-asha DEMO_PASSWORD='choose-one' npm run seed
 *
 *   # real dev project (uses Application Default Credentials):
 *   GCLOUD_PROJECT=<your-dev-project> DEMO_PASSWORD='choose-one' npm run seed
 *
 * Refuses to run against a project whose id contains "prod".
 * No password is hard-coded: DEMO_PASSWORD must be supplied.
 */
import { readFileSync } from "node:fs";
import { join } from "node:path";

import { getApps, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";

type Doc = Record<string, unknown> & { id: string };

async function main(): Promise<void> {
  const project = process.env.GCLOUD_PROJECT ?? process.env.GOOGLE_CLOUD_PROJECT;
  if (!project) throw new Error("Set GCLOUD_PROJECT");
  if (/prod/i.test(project)) throw new Error("Refusing to seed a production project");
  const password = process.env.DEMO_PASSWORD;
  if (!password || password.length < 8) throw new Error("Set DEMO_PASSWORD (min 8 chars)");

  if (getApps().length === 0) initializeApp({ projectId: project });
  const db = getFirestore();
  const auth = getAuth();
  const seed = JSON.parse(readFileSync(join(process.cwd(), "seed", "seed.json"), "utf8")) as Record<string, Doc[]>;

  // Demo accounts: uid == profile id so security rules can match asha_id.
  const emails: Record<string, string> = {
    asha_001: "asha.sunita@demo.boloasha.invalid",
    asha_002: "asha.meena@demo.boloasha.invalid",
    anm_001: "anm.kavita@demo.boloasha.invalid",
  };
  for (const u of seed.users) {
    const email = emails[u.id];
    try {
      await auth.getUser(u.id);
      await auth.updateUser(u.id, { email, password, displayName: String(u.name) });
    } catch {
      await auth.createUser({ uid: u.id, email, password, displayName: String(u.name) });
    }
    await auth.setCustomUserClaims(u.id, {
      role: u.role,
      village_id: u.village_id,
      ...(u.role === "anm" ? { villages: u.assigned_village_ids } : {}),
    });
  }

  const collections: [string, Doc[]][] = [
    ["villages", seed.villages],
    ["users", seed.users],
    ["beneficiaries", seed.beneficiaries],
    ["visits", seed.visits],
    ["followups", seed.followups],
    ["alerts", seed.alerts],
  ];
  for (const [name, docs] of collections) {
    for (let i = 0; i < docs.length; i += 400) {
      const batch = db.batch();
      for (const d of docs.slice(i, i + 400)) batch.set(db.collection(name).doc(d.id), { ...d, synthetic: true }, { merge: true });
      await batch.commit();
    }
    console.log(`seeded ${name}: ${docs.length}`);
  }
  console.log("Demo accounts:", Object.values(emails).join(", "), "(password = DEMO_PASSWORD)");
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
