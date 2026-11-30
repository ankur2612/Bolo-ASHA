<p align="center">
  <img src="docs/images/banner.png" alt="Bolo ASHA — Her Voice. Her Work. Her Impact." width="100%">
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.41-02569B?logo=flutter&logoColor=white">
  <img alt="Firebase" src="https://img.shields.io/badge/Firebase-Auth%20%C2%B7%20Firestore%20%C2%B7%20Functions-FFCA28?logo=firebase&logoColor=black">
  <img alt="Wispr Flow" src="https://img.shields.io/badge/Voice-Wispr%20Flow-176B45">
  <img alt="Claude" src="https://img.shields.io/badge/AI%20extraction-Claude%20Opus%205.5-D97757">
  <img alt="Offline first" src="https://img.shields.io/badge/Offline-first-238653">
  <img alt="Languages" src="https://img.shields.io/badge/हिंदी%20·%20ಕನ್ನಡ%20·%20मराठी-E8A23A">
  <img alt="Tests" src="https://img.shields.io/badge/tests-24%20passing-238653">
</p>

<h3 align="center">“Her voice should be enough to record her work.”</h3>

**Bolo ASHA** is a voice-first fieldwork companion for India's ASHA workers, with a connected **ANM Connect** dashboard for their supervisors. An ASHA speaks naturally in Hindi, Kannada or Marathi. The app transcribes her, extracts a structured health record, reads it back to her, waits for her explicit “haan”, saves it offline, flags high-risk readings for ANM review, and keeps a record of her work so it is never overlooked.

> **Bolo ASHA is not an app for collecting data from ASHA workers. It is an app for giving ASHA workers back their time.**

---

## Contents

- [The problem](#the-problem)
- [See it in 60 seconds (judges)](#see-it-in-60-seconds-judges)
- [Screens](#screens)
- [How a visit is recorded](#how-a-visit-is-recorded)
- [Architecture](#architecture)
- [Voice: Wispr Flow and fallbacks](#voice-wispr-flow-and-fallbacks)
- [Safety principles](#safety-principles)
- [Offline and sync](#offline-and-sync)
- [Data model](#data-model)
- [Security and privacy](#security-and-privacy)
- [Run it](#run-it)
- [Tests](#tests)
- [What is real and what is simulated](#what-is-real-and-what-is-simulated)
- [Project structure](#project-structure)

---

## The problem

Sunita Devi, 38, is an ASHA in a Bihar village. She visits pregnant women, newborns and TB patients, writes everything in paper registers, then types it all again into English-language government apps, often until midnight. The problem is not a lack of technology; it is that technology **adds** work.

Bolo ASHA's promise: no unnecessary typing, no English forms, no re-entry, no lost records, no forgotten follow-ups, and **no unconfirmed medical information**.

## See it in 60 seconds (judges)

No accounts, keys or internet needed. The app starts in a clearly labelled **DEMO** mode with synthetic data.

1. Run the web build (`flutter run -d chrome`) or install the APK.
2. Pick **हिंदी** (or say it).
3. Tap **डेमो शुरू करें / DEMO SHURU KAREIN**, choose a scenario, press **Auto-play**:

| # | Scenario | What you will see |
|---|---|---|
| 1 | Normal pregnancy visit | transcription → extraction → spoken read-back → “Haan, sahi hai” → saved offline → visible on dashboard |
| 2 | Noisy recording | noise warning, partial values kept, “बीपी पूरा नहीं आया। नीचे वाला नंबर?”, correction “Nahi, vajan 54 kilo” updates **only** weight |
| 3 | High-risk pregnancy | BP 150/100 → red flag → ANM review task → alert → follow-up status |
| 4 | Two women named Sunita Devi | “वार्ड 4 की सुनीता देवी या वार्ड 7 की सुनीता देवी?” |
| 5 | Impossible value | “बीपी 310 बाय 80? क्या यह सही है?” → never auto-corrected, asked again |

4. Profile → **ANM डैशबोर्ड खोलें (जज डेमो)**: the same records appear in the ANM dashboard; acknowledge, schedule and complete the case.

Web shortcuts (demo mode only): `/?lang=hi`, `/?role=anm`, `/#/voice?scenario=high_risk&autoplay=1`.

## Screens

<table>
  <tr>
    <td align="center"><img src="docs/images/onboarding.png" width="230"><br><sub>Language choice by voice or tap</sub></td>
    <td align="center"><img src="docs/images/home.png" width="230"><br><sub>Home: daily assistant + one big mic</sub></td>
    <td align="center"><img src="docs/images/home_kn.png" width="230"><br><sub>Same app in ಕನ್ನಡ</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/voice_highrisk.png" width="230"><br><sub>High-risk flag, read-back, confirm</sub></td>
    <td align="center"><img src="docs/images/voice_correction.png" width="230"><br><sub>Noisy input + targeted correction</sub></td>
    <td align="center"><img src="docs/images/meri_mehnat.png" width="230"><br><sub>Meri Mehnat: her recorded work</sub></td>
  </tr>
</table>

<p align="center"><img src="docs/images/beneficiary.png" width="260"><br><sub>Follow-up Guardian: lifecycle, truthful notification status, history</sub></p>

**ANM Connect (Flutter Web, same data)**

<p align="center"><img src="docs/images/anm_overview.png" width="100%"></p>
<p align="center"><img src="docs/images/anm_visits.png" width="100%"></p>

## How a visit is recorded

```mermaid
sequenceDiagram
    actor A as ASHA
    participant App as Bolo ASHA app
    participant STT as Speech engine
    participant X as Extraction
    participant DB as On-device store
    participant FS as Firestore + Functions
    actor N as ANM
    A->>App: taps mic, speaks naturally
    App->>STT: 16 kHz WAV (Wispr Flow) / on-device
    STT-->>App: transcript
    App->>X: offline rules (+ optional Claude, numbers cross-checked)
    X-->>App: fields, beneficiary match, missing / suspicious values
    App->>A: asks ONE question at a time, then reads everything back
    A->>App: "Haan, sahi hai" (or "Nahi, BP 120 by 80")
    App->>DB: save confirmed visit FIRST (never lost)
    DB->>FS: idempotent sync when online
    FS-->>N: high-risk alert (FCM) + dashboard task
    N->>FS: acknowledge / schedule / complete
    FS-->>App: follow-up status back to the ASHA
```

## Architecture

```mermaid
flowchart LR
  subgraph Phone["Android app (Flutter, Riverpod, GoRouter)"]
    UI[Voice UI · Home · Visits · Meri Mehnat]
    VC[Voice state machine]
    RB[Offline rule extractor<br/>hi · kn · mr]
    HV[(Hive store<br/>+ sync queue)]
    UI --> VC --> RB --> HV
  end
  subgraph Web["ANM Connect (Flutter Web)"]
    D[Dashboard · filters · case panel]
  end
  subgraph FB["Firebase (asia-south1)"]
    AU[Auth + role claims]
    FST[(Cloud Firestore<br/>+ security rules)]
    CF[Cloud Functions]
    FCM[Cloud Messaging]
    AC[App Check]
  end
  W[Wispr Flow API]
  WH[Whisper-compatible API]
  CL[Claude API]
  HV <--> FST
  D <--> FST
  VC -->|short-lived JWT| W
  CF -->|org key in Secret Manager| W
  CF --> WH
  CF --> CL
  CF --> FCM --> D
```

The code is feature-first: `core/`, `data/`, and `features/<feature>/` (voice_assistant, visits, beneficiaries, daily_planner, followups, my_work, anm_dashboard, settings, authentication, home).

## Voice: Wispr Flow and fallbacks

Speech goes through one interface (`SpeechRecognitionService`: `startRecording / stopRecording / transcribe / cancel`), so providers swap without touching the voice flow.

| Engine | How | Status |
|---|---|---|
| **Wispr Flow** (primary) | Implemented against Wispr's documented REST API. A Cloud Function exchanges the org key for a 5-minute client JWT (`/generate_access_token`); the app posts base64 **16 kHz WAV** to `/client_api` with a domain dictionary. The org key never ships in the app. | Implemented; **not tested against the live API** (needs a Wispr key). Wispr's docs do not list hi/kn/mr explicitly, so the app automatically falls back on error. |
| Whisper-compatible | `transcribe` Cloud Function proxies compressed AAC/Opus to any OpenAI-Whisper-compatible endpoint (`WHISPER_API_URL`). | Implemented; not tested live. |
| On-device | Android SpeechRecognizer / browser Web Speech (`hi_IN`, `kn_IN`, `mr_IN`); offline with language packs. | Works on device. |
| DEMO | Scripted or typed transcripts, always badged **DEMO**. | Works everywhere, offline. |

Bhashini or Sarvam can be added as one more adapter.

Text-to-speech uses `flutter_tts` with hi-IN / kn-IN / mr-IN, a slightly slower rate, and a female voice where the device has one. All prompts are written in native script so they are pronounced correctly.

## Safety principles

- **Nothing is saved without explicit confirmation**: the green button or a spoken “haan”. Cancelling (“ruko”, “cancel”, “ಬೇಡ”, “थांबा”) discards everything.
- **Missing stays missing.** The extractor never invents a measurement or date; missing required fields get a red border and **one question at a time** (“वजन नहीं बताया। कितना था?”).
- **Corrections touch only what she corrected**, and only the corrected field is read back.
- **Implausible values are questioned, never auto-corrected**: BP outside 70–220, weight outside 30–120 kg, pregnancy month above 9.
- **High-risk is a flag for review, not a diagnosis.** The rule is BP ≥ 140 systolic **or** ≥ 90 diastolic. It is configurable (`ClinicalRules`, function env) and must be validated by qualified clinicians.
  > This is why demo scenario 1 uses 120/80: the brief's example of 130/90 meets the diastolic threshold and is (correctly) flagged.
- **Cloud AI cannot slip in numbers.** Every number returned by Claude must appear in the transcript (checked in the function **and** again in the app). Cloud extraction is opt-in and off by default.
- **Never claims the ANM was contacted.** Alert delivery shows *pending → delivered/failed* from the server, or *DEMO: simulated*.

## Offline and sync

- Confirmed visits are written to Hive **before** any network call. Firestore offline persistence is a second safety net.
- Every record has a **client-generated UUID**, so the queue (keyed by `collection/id`) collapses repeated edits and retries are idempotent.
- Visits and alerts are **create-only** on the server (transactional exists-check), so a retry can never duplicate or overwrite them.
- Follow-ups are edited by both ASHA and ANM. Conflicts resolve **explicitly** (`Followup.resolve`): histories merge by event id, the lifecycle status never regresses, and the version becomes max + 1.
- Status icons: grey cloud = waiting, green cloud = synced, phone = DEMO/on-device only, red = failed (auto-retry every 2 min and on reconnect).
- **Simulate offline** in Profile to demonstrate the whole cycle.

## Data model

| Collection | Key fields |
|---|---|
| `users` | role (`asha`/`anm`), village_id, wards, assigned_asha_ids, fcm_tokens |
| `villages` | name, block |
| `beneficiaries` | category (pregnancy/newborn/tb), husband_name, ward, pregnancy_month, last BP/weight, next_due_date, risk_status, synthetic |
| `visits` | id (UUID), beneficiary_id, asha_id, village_id, visit_type, visited_at, extracted fields, **transcript**, confirmed, confirmed_at, **confirmation_method**, risk_status, risk_reasons, sync_status, followup_id, extraction/transcription source |
| `followups` | status (newCase → awaitingReview → acknowledged → scheduled → completed), scheduled_date, events[], version |
| `alerts` | followup_id, delivery_status (pending/delivered/failed/demoSimulated), attempts |
| `activity_reports` | asha_id, month, counts{activity_code → n}, visit_ids. **No payment amounts.** |
| `daily_plans`, `notifications` | reserved; today's plan is computed on device from due dates |

## Security and privacy

- **Firestore rules** ([`firestore.rules`](firestore.rules)): authenticated only, role claims, an ASHA sees only `asha_id == uid`, an ANM sees only her villages and acts only on follow-ups of her assigned ASHAs, visits and alerts are append-only, and everything else is denied.
- **App Check** on every callable function; **Crashlytics** on Android; **Analytics events carry no names or health data**.
- **Audio**: sent for transcription in memory only. Nothing is uploaded to Storage by default; `storage.rules` allows owner-only, audio-only, < 5 MB uploads for a future consented feature.
- **Secrets**: Wispr, Whisper and Anthropic keys live in Google Secret Manager (`firebase functions:secrets:set`). Firebase client config comes from `--dart-define-from-file`, and `env/*.json`, `.firebaserc`, `google-services.json` and keystores are git-ignored. Run `bash tool/check_secrets.sh` before every push; it fails on anything resembling a key.

## Run it

### 1. Demo mode (zero configuration)
```bash
flutter pub get
flutter run -d chrome          # ASHA app + ANM dashboard (web)
flutter run -d <android-device>
```

### 2. With Firebase
```bash
# one-time
npm i -g firebase-tools && firebase login
firebase use --add                                   # pick your DEV project
cp env/dev.example.json env/dev.json                 # fill in public Firebase config
cp functions/.env.example functions/.env.<project-id>
firebase functions:secrets:set WISPR_FLOW_API_KEY
firebase functions:secrets:set WHISPER_API_KEY
firebase functions:secrets:set ANTHROPIC_API_KEY

# deploy backend
(cd functions && npm ci && npm run build)
firebase deploy --only firestore,storage,functions

# seed synthetic data + demo accounts (refuses project ids containing "prod")
dart run tool/export_seed.dart
cd functions && GCLOUD_PROJECT=<dev-project> DEMO_PASSWORD='<choose>' npm run seed && cd ..

flutter run --dart-define-from-file=env/dev.json
```
Enable Email/Password auth, App Check (Play Integrity, plus reCAPTCHA v3 on web) and FCM in the console.

### 3. Local emulators
```bash
firebase emulators:start --project demo-bolo-asha
cd functions && FIRESTORE_EMULATOR_HOST=localhost:8080 FIREBASE_AUTH_EMULATOR_HOST=localhost:9099 \
  GCLOUD_PROJECT=demo-bolo-asha DEMO_PASSWORD='<choose>' npm run seed
flutter run -d chrome --dart-define-from-file=env/emulator.example.json
```

### Android APK
```bash
flutter build apk --release --dart-define-from-file=env/dev.json   # or without the flag for DEMO
# → build/app/outputs/flutter-apk/app-release.apk
```
Set up a release keystore (`android/key.properties`, git-ignored) before publishing.

### Web (ANM Connect)
```bash
flutter build web --release --no-web-resources-cdn --dart-define-from-file=env/dev.json
firebase deploy --only hosting
```

## Tests

| Suite | Count | Covers |
|---|---|---|
| `test/extraction_test.dart` | 12 | romanised Hindi, Devanagari, Marathi, Kannada script, spoken numbers (“one thirty”, “ek sau tees”, “saadhe baavan”), noisy segments, negation, ambiguity, phonetic names |
| `test/voice_flow_test.dart` | 9 | all 5 demo scenarios end-to-end, cancel, plan query, offline → sync, language switch |
| `functions/test` | 3 | server risk rule, anti-hallucination number guard, report month |

```bash
flutter test && flutter analyze
(cd functions && npm test)
```

## What is real and what is simulated

| Working and verified here | Implemented, needs your credentials to run live | Simulated (badged DEMO) |
|---|---|---|
| Voice state machine, extraction, matching, validation, correction, confirmation | Wispr Flow transcription (+ token function) | Scripted/typed transcripts |
| Offline storage, sync queue, conflict resolution (demo backend) | Whisper-compatible transcription | “Sync” without Firebase (records stay on device) |
| Daily planner, Follow-up Guardian, Meri Mehnat, ANM dashboard | Claude extraction (`extractVisit`) | ANM notification delivery without FCM |
| TTS (device voices), on-device STT | Firestore sync, Auth, FCM, App Check, Crashlytics | |
| Web build, Android release APK | Firestore rules (written, **not yet emulator-tested**) | |

## Project structure
```
lib/
  core/        constants (config, strings hi/kn/mr) · theme · routing · services (TTS) · widgets (logo, common)
  data/        models · local_storage (Hive) · firebase (bootstrap, sync) · repositories · mock_data (synthetic seed)
  features/
    voice_assistant/  speech adapters · extraction (lexicon, rules, matcher, cloud) · controller · screens
    visits/ beneficiaries/ daily_planner/ followups/ my_work/ anm_dashboard/ settings/ authentication/ home/
functions/src/  transcription · extraction · visits · alerts · notifications · reports
firestore.rules · storage.rules · firestore.indexes.json · firebase.json · env/*.example.json
```

---

<sub>All beneficiary data in this repository is **synthetic demonstration data**; it describes no real patient. Clinical thresholds are placeholders pending professional review. The app supports, and never replaces, the judgement of ASHAs, ANMs and clinicians.</sub>
#Testing
