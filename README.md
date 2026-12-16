# Noor AI

Noor AI is an offline-first Flutter app for Qur’an reading, verified recitation, Tajweed study and Hifz (memorisation) tracking. AI is used **only** for bounded study-planning and quiz guidance; it never produces Qur’anic text or religious rulings.

Targets: **iOS, Android and web**. State management: **Provider only** (single approach; no Riverpod/BLoC mix). Persistence: **Supabase Auth + Postgres** (primary), with **Firebase Auth + Cloud Firestore** kept as a legacy fallback; the verified Qur’an dataset is bundled as an asset. LLM calls are direct Dart HTTP calls to any OpenAI-compatible chat-completions endpoint — no separate backend or database.

## Features

- **Reading** — verified Uthmani text with a toggle for the IndoPak script, Saheeh International meanings plus Urdu, Indonesian, Turkish and Persian translations, transliteration, Tajweed colouring, day/night reader, bookmarks with collections, last-read resume, full-text search (Arabic, translation, transliteration, references), word-by-word meanings with per-word audio, verse notes and highlights, a mushaf page mode (page-by-page with Juz/Hizb navigation, Sajda list), tafsir from Quran.com (English Ibn Kathir, Urdu Bayan ul Quran, cached), thematic reading plans, a daily quiz card, verse share cards and `noorai://surah/2/255` deep links.
- **Study** — Tajweed lessons and quizzes, an Arabic Lab (grammar lessons + most-frequent-word explorer built on the word-by-word data), Hifz plans with spaced revision, Hifz practice modes (first words / hidden / peek / listen & recall) with self-grading, a Recite & Check screen (Whisper transcription diffed word-by-word against the verse), Mutashabihat look-alike warnings, vocabulary flashcards with SRS, per-plan reminders, a revision-interval editor, daily reading goals, an activity heatmap, a Khatm (whole-Qur’an) tracker with a completion certificate, a 14-badge achievement system, progress share cards and a record-and-compare recitation screen.
- **Worship** — prayer times (pure-Dart astronomy, five calculation methods, Hanafi/Shafi Asr, geolocated or manual location), Qibla compass, per-prayer Adhan notifications with an adhan sound and per-prayer minute offsets, a curated duas library, Ramadan mode (Khatm plan, Taraweeh tracker, live Suhoor/Iftar countdown with reminders), a Hijri calendar with important Islamic days, a Tasbih counter, a Zakat calculator, a Sunnah fasting tracker and a Hajj & Umrah guide.
- **Library** — 283 duas (Hisn al-Muslim) and a searchable 380-hadith library (Bukhari, Muslim, Nawawi 40, Abu Dawud, Tirmidhi, Malik, Ibn Majah, Nasa’i) with authenticity badges, Hadith-of-the-Day and Dua-of-the-Day cards, a Janazah guide, a Seerah timeline and a daily verse card on the home screen.
- **AI companion** — bounded study planning and quiz guidance over progress metadata only, with a deterministic local fallback, saved conversation history and voice input (Groq Whisper).
- **Audio** — streamed recitation with four reciters, whole-surah playback with verse sync and lock-screen controls, repeat / speed / sleep-timer modes, per-ayah and full-surah offline downloads and a private recitation recorder.
- **Accounts** — Supabase email/password with email verification, password recovery and anonymous guest sessions; guest sessions can be upgraded to full accounts without losing progress; TOTP two-factor authentication; profile hub with password change, automatic cloud backup (Supabase Storage), backup export/restore/share, family/teacher links with assignments and comment threads, Halaqah study circles with group goals, and account deletion (Edge Function).
- **Offline-first data** — cached study documents with a pending-write sync queue that drains when connectivity returns, plus multi-device live sync via Supabase Realtime.
- **Reminders** — daily Hifz revision notifications and prayer Adhan notifications (`flutter_local_notifications`), in English or Urdu.
- **Interface** — Emerald & Gold design system, branded splash and one-time onboarding, a kids mode, About/Privacy/Feedback screens, a dedicated Settings screen, AMOLED and seeded Material You themes, Android app shortcuts and a Quick Settings tile, adaptive + monochrome launcher icons, predictive back, a tablet/landscape navigation rail, and UI in ten languages: English, Urdu, Arabic, Hindi, Bengali, Persian, Indonesian, Malay, Pashto and Turkish (RTL for Urdu, Arabic, Persian and Pashto).
- **Home-screen widgets** — Android verse-of-the-day (English/Urdu, configurable verse, theme and text size) and next-prayer widgets.

## Contents

- `lib/data/` — typed models, Supabase/Firebase/LLM data sources, repository implementations
- `lib/domain/` — repository interfaces, entities, scheduling/prompt/parsing services
- `lib/state/` — Provider `ChangeNotifier` controllers
- `lib/presentation/` — screens and reusable widgets
- `assets/quran/` — verified, bundled Qur'an text (Uthmani and IndoPak), Urdu translations, word-by-word data, metadata and Tajweed annotation samples
- `assets/seed/` — Tajweed rules, lessons and vetted sample quizzes
- `scripts/fetch_seed_data.mjs` — regenerates the verified dataset from AlQuran Cloud
- `firestore.rules`, `firebase.json`, `firestore.indexes.json` — security rules and Firebase config
- `.env.example` — configuration template (copy locally; never commit a filled copy)

## Quick start (no credentials)

```powershell
flutter pub get
flutter run -d chrome
# or, with a connected device/emulator:
flutter run
```

With no backend config the app opens in **offline demo mode** using a seeded in-memory repository (`lib/data/sources/in_memory_study_data_source.dart`) and the bundled Qur’an dataset. The AI companion uses its deterministic local planner; no network calls are made.

## Supabase setup (primary backend)

Supabase backs authentication, study data and user media:

1. Create a Supabase project and copy its URL plus publishable key (`sb_publishable_…`; legacy anon keys work via `SUPABASE_ANON_KEY`).
2. Run the SQL migrations in order in the Supabase SQL editor (or `supabase db push`):
   - `supabase/migrations/001_storage_buckets.sql` — `avatars` and `recitations` buckets with owner-scoped RLS.
   - `supabase/migrations/002_study_documents.sql` — `study_documents` table (one row per user/collection/document) with owner-only RLS.
   - `supabase/migrations/003_realtime.sql` — enables Realtime on `study_documents` for multi-device sync.
   - `supabase/migrations/004_family_and_backups.sql` — private `backups` bucket, `family_links` (teacher/family mode) with RLS and the read-only teacher policy on `study_documents`.
   - `supabase/migrations/005_assignments_halaqah.sql` — teacher assignments + comments and Halaqah circles with membership RLS and aggregate-progress RPCs.
3. Enable **Authentication → Providers → Email** (email confirmation on) and **Anonymous Sign-Ins**.
4. Under **Authentication → URL Configuration**, add `noorai://auth-callback` to the redirect allow list so verification emails deep-link back into the app.
5. For production email delivery, configure custom SMTP (**Authentication → Emails → SMTP Settings**); the Noor project uses Brevo (`smtp-relay.brevo.com:587`). The themed confirmation template lives in `supabase/templates/confirm_signup.html`.
6. Deploy the account-deletion function (used by Profile → Delete account):

   ```powershell
   supabase functions deploy delete-account --project-ref nyegigveknyaromxhzgq
   ```

7. Fill `.env` and run with `--dart-define-from-file=.env`:

   Optional hardening: TOTP two-factor authentication is available from Profile → Security. CAPTCHA additionally needs a `CAPTCHA_SITE_KEY` dart-define, the secret configured in **Authentication → Attack Protection**, and a captcha provider widget.

   ```powershell
   flutter run -d chrome --dart-define-from-file=.env
   ```

   Individual `--dart-define=KEY=value` flags work too. No secrets are committed.

## Firebase setup (legacy fallback)

Used only when Supabase is not configured. The same app then runs on Firebase Auth + Firestore:

1. Create a Firebase project and register Android (`com.noorai.noor_ai`), iOS (`com.noorai.noorAi`) and web apps. Add the generated `google-services.json` / `GoogleService-Info.plist` to the platform folders locally (they are gitignored).
2. Enable **Authentication → Sign-in Method → Email/Password** and **Anonymous**.
3. Create a **Cloud Firestore** database. Deploy the included rules:

   ```powershell
   firebase login
   firebase deploy --only firestore:rules
   ```

   The rules in `firestore.rules` restrict every collection to documents whose `uid` equals `request.auth.uid`; cross-user reads/writes are denied. Collections: `users`, `bookmarks`, `readingProgress`, `tajweedProgress`, `hifzPlans`, `memorizedVerses`, `revisionLogs`, `aiPlans`, `quizzes`.
4. Fill the Firebase client values in `.env`. Native Firestore persistence is enabled in `FirestoreStudyDataSource.configurePersistence`; web uses the browser’s own cache.

## LLM configuration

The companion calls `{NOOR_LLM_BASE_URL}/chat/completions` directly with `Authorization: Bearer <key>`, `response_format: json_object`, configurable model, max tokens, temperature, timeout and retry/backoff. Defaults are in `.env.example`:

```powershell
NOOR_LLM_BASE_URL=https://api.openai.com/v1
NOOR_LLM_MODEL=gpt-4o-mini
NOOR_LLM_API_KEY=your-local-key
NOOR_LLM_MAX_TOKENS=700
NOOR_LLM_TEMPERATURE=0.2
NOOR_LLM_TIMEOUT_SECONDS=12
NOOR_LLM_MAX_RETRIES=2
NOOR_LLM_MAX_TOKENS_FIELD=max_tokens
```

Some providers use `max_completion_tokens`; set `NOOR_LLM_MAX_TOKENS_FIELD` accordingly. Versioned prompt templates live in `lib/domain/services/prompt_builder.dart`. Responses are parsed into typed Dart models with strict length/range validation; any Arabic script in a generated plan is rejected as a defence-in-depth measure. If the LLM is unconfigured, times out or fails, the repository first reuses a cached Firestore plan and otherwise generates a deterministic local plan from real progress metadata. The UI labels the source (`LLM`, `CACHE`, `LOCAL`).

## User media (avatars and recitations)

Two Supabase Storage buckets hold user media, avoiding Firebase Storage costs:

- `avatars` — public read, owner-only write (`<uid>/avatar.img`)
- `recitations` — private (`<uid>/recitation_*.m4a`), read through 5-minute signed URLs

`supabase/migrations/001_storage_buckets.sql` creates the buckets and the row-level policies that scope every object to `<auth.uid()>/`.

Profile photos are picked from the gallery from the Home avatar button. Recitations are recorded from **My recitations** (Home chip or Tajweed mic button) on iOS/Android; the web build deliberately disables recording because microphone capture is platform-specific. Recordings are private practice audio — they are never sent to the LLM and are not used as Qur’anic source text.

> **Identity note:** media is scoped to the signed-in Supabase user, so it follows the account (and anonymous guest sessions follow the device session).

## Verified Qur’an data and attribution

`node scripts/fetch_seed_data.mjs` downloads and commits the bundled dataset from **AlQuran Cloud** (an Islamic Network service, <https://alquran.cloud/api>, <https://alquran.cloud/terms-and-conditions>). The checked-in JSON is what the app reads at runtime, so reading works offline and no LLM is ever asked for Qur’anic text.

- Arabic text: `quran-uthmani` edition (Uthmani text curated by Tanzil.net / Quran Academy). AlQuran Cloud permits use, storage and display of the text; credit is given here and in-app under “Verified data sources”.
- English meanings: `en.sahih` edition — **Saheeh International**; translation copyright belongs to the translator and is credited here.
- Transliteration: `en.transliteration` edition from AlQuran Cloud, credited here.
- Tajweed colour markup: `quran-tajweed` edition; marker codes and colour meanings follow the [AlQuran Cloud Tajweed guide](https://alquran.cloud/tajweed-guide).
- Recitation audio: streamed from `https://cdn.islamic.network/quran/audio/128/ar.alafasy/{globalAyahNumber}.mp3` — **Mishary Rashid Alafasy**. Audio is streamed for personal/educational use; recitation copyright remains with the reciter. No audio is generated, recorded or redistributed by this app.

The Qur’an text is kept exactly as supplied (diacritics and Uthmani spelling preserved). Translations and recitations are human-produced, credited sources — never model output.

## AI safety

A visible disclaimer appears on Home and the Study companion, and in prompt templates:

> AI guidance is for study planning, pacing and Tajweed practice only. It is not a fatwa, tafsir or religious ruling. For religious questions, consult a qualified scholar.

`lib/core/ai_safety.dart` blocks requests for rulings/fatwa/tafsir and requests to write, translate or reconstruct verses **before** any HTTP call. The system prompt repeats these prohibitions and requires JSON-only study-planning output. Prompts contain only progress metadata (counts, surah numbers, rule IDs) — never Qur’anic text. Tests cover refusal behaviour and prompt constraints.

## Tests and validation

```powershell
flutter analyze
flutter test
```

Tests cover:

- revision scheduling (intervals, recall reset, daily queue ordering, streaks)
- strict structured quiz JSON parsing (including malformed input)
- AI prompt safety constraints and absence of scripture in prompt context
- widget-level reading flow (Arabic RTL text, bookmark toggle, last-read save)
- media path conventions for Supabase buckets (owner-scoped, filesystem-safe names)
- first-run flow (splash → one-time onboarding → auth) and auth mode switching
- password recovery (persisted recovery flag, set-new-password gate) and forgot-password email
- study-data export through the repository
- reminder message/time helpers
- pixel goldens for the splash and onboarding screens (English, Urdu RTL, light and dark); they are platform dependent, tagged `golden`, and excluded from CI via `flutter test --exclude-tags golden`.

## Seeded demo dataset

`InMemoryStudyDataSource.loadDemoSeed()` loads a small demo profile with a bookmark, last-read position, one Hifz plan, a memorised verse, revision history and Tajweed progress. It is used automatically when no backend is configured. Run `node scripts/fetch_seed_data.mjs` to refresh the verified Qur’an/Tajweed assets; edit `assets/seed/tajweed_seed.json` to adjust the educational rule lessons and sample quizzes.

## Known limitations

- Recitation audio requires internet access to the AlQuran Cloud CDN unless the ayah was downloaded from the reader; reading text, translations, transliteration and Tajweed annotations remain fully offline.
- Firestore’s native persistent cache works on iOS/Android (legacy Firebase mode). In Supabase mode, study writes are queued locally and flushed when connectivity returns, but reads need a connection the first time.
- A real LLM plan requires a configured compatible endpoint and key; otherwise the labelled offline planner/cached plan is used.
- AI quizzes are short study questions about rule descriptions, not religious verdicts or tafsir.
- The home-screen widget and revision reminders are Android/iOS features; the web build runs without them.
