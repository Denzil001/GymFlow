# GYMFLOW Development Checkpoints

Use this file to resume work cleanly at any point after a session or usage-limit reset.

**Chosen Stack:** Flutter (Mobile, Tablet, Desktop, Web) + Supabase (Auth, Postgres + RLS, Edge Functions, `pg_cron`) + Vendor-agnostic WhatsApp Business API (Meta Cloud API / Twilio adapter)
**Theme:** `Obsidian Precision` (`#0C0C0C` / `#131313` surfaces, `#FFFFFF` primary, `Hanken Grotesk` + `Space Grotesk`, semantic status badges)
**Stitch Project:** `GYMFLOW` (`projects/5282482436824669304`) — Keeping all 10 page types, demo data configurable/swappable, physical access-control/RFID/NFC/biometric/turnstile copy removed.

---

## Completed Checkpoints

- [x] **Checkpoint 0 — Audit, Plan & Tooling Check**
  - Audited all 30 Stitch screens + created [implementation_plan.md](file:///C:/Users/USER/.gemini/antigravity/brain/49b729cb-e5a8-4b47-956d-27dd8424893c/implementation_plan.md).
  - Verified `Flutter 3.47.5`, `Dart 3.13.4` (Windows).

- [x] **Checkpoint 1 & 2 — Stitch Design Fixes**
  - Updated via `StitchMCP:edit_screens`:
    - Mobile `Members` (`c11e985cbf734f6884dcad451932a62a`): removed Search Active Overlay & fake keyboard, replaced broken logo with inline SVG, added checkboxes on all directory cards, added `Mark Due` to batch bar, added `Sort: Days Left`, added `Expires in Xd` pills, tapped card -> Details, unified 4-tab bottom nav.
    - Mobile `Member Details` (`9c8dd53b09ec4be4b2913b9952fbe3f1`), `Import` (`bb8a8d0396ff4c98b076d1664f98fe1e`), `Account` (`0e583087f381412ebcd745965b41a057`), `Status History` (`7dbafeb4a0684cf294e510e475e6d43c`).
    - Tablet & Desktop `Account` (`ccacf70e5c034bc88ae7223f9d543469`, `8c870949cfe24ae89f66e7717fb8ec01`), `Members` (`c57d2503867a4b8eb33acaa91f840b30`, `e1da243db1664c5c954a1b5bbd0e58f8`), `Import`, `Member Details`, `Status History`, `Analytics`, `Subscription Renewal`, `Login`.
  - Note: Mobile `Update Payment Status` (`76a2ef230a6a45c8b4a693fc9a98ec1`) returned `Requested entity was not found` in `edit_screens`; patched HTML is saved locally at `scratch/screens/08_fixed.b64` and fixed directly in Flutter (`lib/features/payments/update_payment_sheet.dart`).

- [x] **Checkpoint 3 — Supabase Backend, Schema & Edge Functions**
  - `supabase/migrations/001_initial_schema.sql` (`profiles`, `gyms`, `gym_staff`, `saas_subscriptions`, `members`, `payments`, `whatsapp_dispatches`, `status_events`, RLS policies, `refresh_expired_memberships()`).
  - `supabase/functions/send-whatsapp-reminders/index.ts` (Meta Cloud API + Twilio adapter gated by active monthly maintenance subscription).
  - `supabase/functions/whatsapp-webhook/index.ts` & `supabase/functions/subscription-webhook/index.ts`.
  - `supabase/seed.sql`.

- [x] **Checkpoint 4, 5 & 6 — Flutter Multi-Platform App & Verification**
  - Scaffolded Flutter project for Android, iOS, Web, Windows, macOS (`pubspec.yaml`, `lib/main.dart`).
  - `lib/core/theme/obsidian_theme.dart` (`Obsidian Precision` theme).
  - `lib/core/models/gymflow_models.dart`, `lib/core/state/gymflow_state.dart`, `assets/data/demo_seed.json` (editable at runtime via `Account > Demo Data Manager`).
  - `lib/core/widgets/adaptive_shell.dart` (`<600px` bottom bar, `600..1024px` rail, `>=1024px` 256px sidebar).
  - `lib/features/`: `auth/login_screen.dart`, `members/members_screen.dart`, `members/member_details_screen.dart`, `payments/update_payment_sheet.dart`, `import_members/import_screen.dart`, `analytics/analytics_screen.dart`, `account/account_screen.dart`, `account/subscription_renewal_screen.dart`.
  - `lib/core/services/excel_service.dart` (`.xlsx` / `.csv` import validation + `.xlsx` export).
  - Verified `flutter analyze` (0 issues) and `flutter test` (`+3: All tests passed!` across Desktop `1280x800`, Tablet `768x1024`, Mobile `390x844`).

---

## Next Optional Checkpoint (Live Deployment Wiring)

- [ ] **Checkpoint 7 — Connect Live Supabase Project & WhatsApp Vendor Keys**
  - Run `supabase/migrations/001_initial_schema.sql` against your Supabase project and deploy the 3 Edge Functions.
  - Configure Google OAuth redirect URLs + `META_WA_*` or `TWILIO_*` secrets in Supabase Edge Function secrets.
  - Wire `Supabase.initialize(...)` in `lib/main.dart` and add a `SupabaseDataRepository` alongside the demo seed loader.
