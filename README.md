# GymFlow

A multi-platform gym membership, fee collection, and automated WhatsApp reminder manager built with **Flutter** and **Supabase**, styled with the **Obsidian Precision** dark design system.

Supports **Android, iOS, Web, Windows, and macOS** from a single codebase.

---

## Features

- **Adaptive Multi-Platform Layout (`Obsidian Precision`)**
  - Responsive navigation shell (`AdaptiveShell`): bottom navigation bar on mobile (`< 600px`), navigation rail on tablets (`600px–1023px`), and fixed sidebar on desktop (`>= 1024px`).
  - Instant member search overlay (`Ctrl+K` / `Cmd+K` or top-bar search).
- **Google OAuth & Multi-Branch Gym Management**
  - Google Sign-In & Sign-Up flows (`supabase_flutter`), including a local loopback PKCE OAuth server for desktop (`Windows` / `macOS`).
  - Multi-gym branch switcher and trainer team invites via expiring invite codes (`gym_invites` + `join_gym_by_code` RPC).
- **Member Directory & Audit Trail**
  - Filter by **All**, **Pending Dues**, or **Expiring Soon** (paid members expiring within 7 days).
  - Sort by **Days Left**, **Most Overdue**, **Name**, or **Newest**.
  - Long-press multi-select batch bar to mark **Paid**, **Mark Due**, or **Send WhatsApp** reminders.
  - Per-member **Payment History** ledger and **Status Audit History** (`status_events`).
- **Flexible Billing Cycles, Plans & Offer Schemes**
  - Anchored monthly billing cycles (`BillingCycleHelper`) with month-end date clamping and overdue cycle roll-forward.
  - Per-gym **Membership Plans** (`gym_plans`, defaulting to `Standard Plan` at ₹500/mo) and multi-month **Offer Schemes** (`gym_schemes`).
  - Full, **Partial**, **Waiver** (including late-fee waivers), and **Advance Multi-Month** payment recording, plus automatic tier upgrade suggestions when paying a higher plan amount.
- **Excel / CSV Roster Import & Export**
  - Bulk import `.xlsx` or `.csv` files (`Name, Phone, Plan, Fee, Joined YYYY-MM-DD, Status, LastPaidMonthsAgo`) with row validation preview, downloadable `.xlsx` template, and roster export (`ExcelMemberService`).
- **Revenue & Dues Analytics**
  - Collection progress (`Billing Pulse`), overdue aging buckets (`<=15d`, `16–30d`, `31–60d`, `>60d`), and partial-payment breakdowns.
- **Vendor-Agnostic WhatsApp Reminders**
  - Edge Function dispatcher (`send-whatsapp-reminders`) supporting **Meta WhatsApp Cloud API** and **Twilio**, plus delivery status webhook tracking (`whatsapp-webhook`) and SaaS maintenance billing webhook (`subscription-webhook`).

---

## Tech Stack

- **Frontend:** Flutter (Dart SDK `^3.13.4`), `flutter_riverpod`, `go_router`, `supabase_flutter`, `google_fonts`, `excel`, `file_picker`, `intl`, `shared_preferences`, `uuid`
- **Backend:** Supabase (PostgreSQL + Row Level Security, Google OAuth, Deno Edge Functions)

---

## Project Structure

```text
lib/
├── core/
│   ├── config/          # Supabase URL & publishable key (--dart-define overrides)
│   ├── models/          # GymBranch, GymPlan, GymScheme, GymMember, PaymentRecord, etc.
│   ├── services/        # SupabaseSyncService, ExcelMemberService, desktop loopback OAuth
│   ├── state/           # Riverpod GymFlowNotifier & GymFlowState
│   ├── theme/           # Obsidian Precision theme & color tokens
│   ├── utils/           # BillingCycleHelper (anchored cycle & month-end math)
│   └── widgets/         # AdaptiveShell, MemberSearchOverlay
└── features/
    ├── account/         # Branch settings, plans/schemes, WhatsApp template, SaaS billing
    ├── analytics/       # Collection KPIs, overdue aging, partial-payment breakdown
    ├── auth/            # Google Sign-In/Sign-Up & post-OAuth gym setup
    ├── import_members/  # Manual add form & .xlsx/.csv bulk roster importer
    ├── members/         # Directory, member details, status audit timeline
    └── payments/        # Payment update modal sheet & payment history ledger

supabase/
├── migrations/          # 001_initial_schema.sql .. 007_fix_gyms_insert_rls.sql
├── functions/
│   ├── send-whatsapp-reminders/
│   ├── subscription-webhook/
│   └── whatsapp-webhook/
└── seed.sql             # Configurable demo dataset reference

test/
├── desktop_oauth_test.dart
├── s25_mobile_ui_test.dart
└── widget_test.dart
```

---

## Getting Started

### 1. Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart `^3.13.4`)
- A [Supabase](https://supabase.com/) project (with Google OAuth enabled)
- Optional: [Supabase CLI](https://supabase.com/docs/guides/cli) to apply migrations and deploy Edge Functions

### 2. Configure & Run the App

Install dependencies:

```bash
flutter pub get
```

`lib/core/config/supabase_config.dart` reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` at compile time via `--dart-define` or `--dart-define-from-file` (no credentials are committed in the repository).

Copy [.env.example.json](.env.example.json) to `.env.json` (already gitignored) and fill in your Supabase project URL and publishable key:

```bash
cp .env.example.json .env.json
flutter run --dart-define-from-file=.env.json
```

Or pass the values inline:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<your-project-ref>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<your-supabase-publishable-key>
```

### 3. Supabase Backend Setup

1. **Apply database migrations** in order (`001_initial_schema.sql` through `007_fix_gyms_insert_rls.sql`):
   ```bash
   supabase db push
   ```
   *(Or run each SQL file sequentially in the Supabase SQL Editor.)*

2. **Configure Google OAuth redirect URLs** in Supabase Authentication settings:
   - Mobile deep link: `com.gymflow.app://login-callback`
   - Desktop loopback: `http://localhost:<port>/login-callback` (allow `http://localhost:*/login-callback` or wildcard localhost redirects)
   - Web: your hosted web origin

3. **Deploy Edge Functions** & set secrets:
   ```bash
   supabase functions deploy send-whatsapp-reminders
   supabase functions deploy whatsapp-webhook
   supabase functions deploy subscription-webhook
   ```
   Set the provider secrets required for your chosen WhatsApp / billing integrations:
   - **Meta Cloud API:** `META_WA_ACCESS_TOKEN`, `META_WA_PHONE_NUMBER_ID`, `META_WA_VERIFY_TOKEN`
   - **Twilio WhatsApp:** `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_WHATSAPP_FROM`

4. **Optional daily expiry cron:** Schedule `public.refresh_expired_memberships()` daily via `pg_cron` (executable by `service_role`) to transition expired `paid` members to `due`.

---

## Testing

Run static analysis and the unit/widget test suite:

```bash
flutter analyze
flutter test
```

The test suite covers billing cycle math, Excel/CSV import/export round-trips, desktop loopback PKCE OAuth, partial payments, plan auto-upgrades, offer schemes, and responsive layouts across mobile (`360x780`, `390x844`), tablet (`768x1024`), and desktop (`1280x800`, `1280x900`).

---

## Security Notes

- **Client config:** `SUPABASE_PUBLISHABLE_KEY` is a client-safe public key enforced by PostgreSQL Row Level Security (`RLS`). Never place `SUPABASE_SERVICE_ROLE_KEY`, Meta tokens, or Twilio auth tokens in Flutter client code.
- **Production hardening checklist:**
  - Verify webhook signatures (`X-Hub-Signature-256` / `X-Twilio-Signature` / `x-razorpay-signature` / `Stripe-Signature`) in `whatsapp-webhook` and `subscription-webhook` before trusting incoming POST payloads.
  - Restrict the `saas_subscriptions` client RLS policy to `FOR SELECT` if subscription status/quotas should only be mutated server-side by `subscription-webhook`.
