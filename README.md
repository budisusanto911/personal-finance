# SakuChat — Personal Finance AI

> *"Gue ingin membuat aplikasi keuangan yang bisa diajak ngobrol, bukan cuma diisi."*

Stack: **Flutter** (Riverpod + GoRouter + `fl_chart`) + **Supabase** (PostgreSQL + RLS + SQL RPCs + Edge Functions) + **NVIDIA NIM API** (OpenAI-compatible, provider-agnostic).

---

## Struktur Project

```text
├── lib/
│   ├── main.dart
│   ├── core/
│   │   ├── config/app_config.dart
│   │   ├── services/report_export_service.dart  # Export PDF & CSV (Premium)
│   │   ├── theme/app_theme.dart
│   │   └── utils/
│   │       ├── payday_cycle.dart          # Kalkulasi siklus gajian (Tgl 1–28)
│   │       └── rupiah_formatter.dart
│   ├── domain/models/finance_models.dart
│   ├── data/
│   │   ├── billing_service.dart           # Abstraksi RevenueCat / Play Billing + Simulasi Pro
│   │   ├── finance_repository.dart        # Live Supabase + Interactive Demo Mode
│   │   └── local_indonesian_parser.dart   # Parser bahasa gaul Indonesia (offline/demo)
│   └── presentation/
│       ├── providers/app_providers.dart
│       ├── router/app_router.dart
│       ├── screens/
│       │   ├── onboarding_screen.dart     # 3-step Onboarding (Nama, Persona, Gajian & Budget)
│       │   ├── auth_screen.dart           # Login / Register Supabase Cloud
│       │   ├── chat_screen.dart           # Chat-first + Scan Struk/QRIS + Voice Note (id-ID)
│       │   ├── reports_screen.dart        # Weekly Check-in + Budget + Donut Chart
│       │   └── wallets_profile_screen.dart# Dompet + Persona AI + Kuota Free/Pro
│       └── widgets/
│           ├── edit_transaction_sheet.dart
│           ├── money_wrapped_sheet.dart   # Shareable Money Wrapped Card (Anti-Boncos Score)
│           └── premium_paywall_sheet.dart # Paywall Rp 19rb/bln + Simulasi Pro (Demo)
├── supabase/
│   ├── config.toml
│   ├── migrations/
│   │   ├── 20261230000001_initial_schema.sql  # Tabel, RLS, Auto-seed user, SQL RPCs
│   │   └── 20261230000002_multimodal_quota.sql# Kuota scan struk & flag onboarding
│   └── functions/
│       ├── .env.example
│       └── ai-chat/
│           ├── index.ts                   # NVIDIA NIM OpenAI-compatible + Vision orchestrator
│           └── schema.ts                  # JSON extractor & validator
└── test/
    └── local_indonesian_parser_test.dart
```

---

## Cara Jalanin Cepat (Interactive Demo Mode — Tanpa API Key Dulu)

Cocok buat langsung tes UI, edit transaksi, ganti persona AI, dan rekam demo:

```bash
# 1. Generate folder native android/ & ios/ sesuai versi Flutter lokalmu
flutter create . --platforms=android,ios --org com.sakuchat

# 2. Install dependencies
flutter pub get

# 3. Jalankan unit test
flutter test

# 4. Run di emulator / HP
flutter run
```

> **Permission Native (Setelah `flutter create .`):**
> - **Android (`android/app/src/main/AndroidManifest.xml`):** Tambahkan `<uses-permission android:name="android.permission.RECORD_AUDIO"/>` dan `<uses-permission android:name="android.permission.CAMERA"/>` untuk fitur Voice Note & Scan Struk.
> - **iOS (`ios/Runner/Info.plist`):** Tambahkan `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSMicrophoneUsageDescription`, dan `NSSpeechRecognitionUsageDescription`.

---

## Cara Connect ke Live Supabase + NVIDIA NIM API

### 1. Ambil API Key NVIDIA NIM (Gratis buat dev/beta)
1. Buka `https://build.nvidia.com` dan login akun NVIDIA Developer.
2. Pilih model (rekomendasi: `qwen/qwen2.5-72b-instruct`) → klik **Get API Key** (`nvapi-...`).

### 2. Setup Database & Edge Function di Supabase
```bash
# Login & link ke project Supabase kamu
supabase login
supabase link --project-ref <PROJECT_REF>

# Push migrasi tabel, RLS, trigger auto-seed, dan SQL RPCs
supabase db push

# Set secrets NVIDIA NIM di Edge Function (provider-agnostic!)
supabase secrets set \
  AI_BASE_URL=https://integrate.api.nvidia.com/v1 \
  AI_API_KEY=nvapi-xxxxxxxxxxxxxxxxxxxx \
  AI_CHAT_MODEL=qwen/qwen2.5-72b-instruct \
  AI_VISION_MODEL=nvidia/nemotron-nano-12b-v2-vl

# Deploy Edge Function ai-chat
supabase functions deploy ai-chat
```

### 3. Hubungkan Flutter ke Supabase
Salin `.env.example` menjadi `.env`, isi kredensial project Supabase-mu, lalu tambahkan `.env` ke `assets:` di `pubspec.yaml` (atau jalankan langsung via `--dart-define`):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<PROJECT_REF>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<YOUR_ANON_KEY>
```

> **Catatan Provider-Agnostic:** Kapan pun nanti mau ganti atau pindah ke OpenRouter, Groq, OpenAI, atau Gemini saat scale produksi, cukup ubah `AI_BASE_URL`, `AI_API_KEY`, dan `AI_CHAT_MODEL` lewat `supabase secrets set` tanpa mengubah satu baris pun kode Flutter.
