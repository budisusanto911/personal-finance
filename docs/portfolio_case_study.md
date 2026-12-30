# Portfolio Case Study: SakuChat — Conversational Personal Finance AI

Dokumen ini siap kamu pakai untuk halaman portfolio web, GitHub showcase, resume, maupun postingan LinkedIn.

---

## 1. Executive Summary
**SakuChat** adalah aplikasi mobile *personal finance* berbasis AI (Android & iOS) yang dirancang untuk menghilangkan friksi pencatatan keuangan harian anak muda Indonesia. Alih-alih mengisi form berulang, pengguna cukup mengobrol lewat teks bahasa gaul, suara, atau foto struk/screenshot QRIS — dan AI secara otomatis memecah transaksi, mengategorikan, serta menjawab pertanyaan finansial berdasarkan data aktual.

- **Role:** Full-Stack Mobile & AI Engineer (Solo Builder)
- **Tech Stack:** Flutter (Riverpod, GoRouter, `fl_chart`, `pdf`), Supabase (PostgreSQL, Row Level Security, SQL RPCs, Deno Edge Functions), NVIDIA NIM API (OpenAI-compatible LLM & Vision)
- **Monetization Model:** Freemium SaaS (Free daily logging + Premium multimodal/analytics/export)

---

## 2. Problem & Product Insight
Sebagian besar pengguna berhenti mencatat pengeluaran dalam minggu pertama karena dua masalah:
1. **High Input Friction:** Terlalu banyak klik untuk mencatat pengeluaran kecil (*kopi 28rb, parkir 3rb*).
2. **Low Actionability:** Grafik pasif tidak menjawab pertanyaan sehari-hari seperti *"Aman nggak weekend ini beli sepatu 600rb?"*.

**Solusi Produk:** Antarmuka **Chat-First** dengan *Interactive Editable Transaction Cards* di dalam percakapan, dilengkapi **3 AI Persona** (*Bestie Suportif*, *Coach Realistis*, *Mode Roasting*) dan **Shareable Money Wrapped** untuk mendorong retensi organik.

---

## 3. Key Engineering Decisions (Nilai Jual Teknis)

### A. Hybrid LLM + Deterministic SQL Aggregation (Zero Math Hallucination)
LLM tidak pernah diizinkan menghitung saldo atau total pengeluaran sendiri.
- **NVIDIA NIM** bertugas melakukan *intent classification*, ekstraksi multi-item JSON (mendukung slang lokal seperti `ceban`, `goceng`, `28rb`, `6,5jt`), dan penyusunan respons sesuai persona.
- **PostgreSQL RPC Functions** (`get_monthly_summary`, `get_category_breakdown`, `get_wallet_balances`) menghitung seluruh agregasi secara deterministik dan aman di bawah **Row Level Security (`auth.uid() = user_id`)**.

### B. Provider-Agnostic AI Gateway di Supabase Edge Functions
Seluruh panggilan AI diproksikan melalui Supabase Edge Function (`ai-chat`) menggunakan antarmuka standar **OpenAI-compatible** (`AI_BASE_URL`, `AI_API_KEY`, `AI_CHAT_MODEL`, `AI_VISION_MODEL`):
- API key tersimpan aman di sisi server (tidak pernah terpapar di APK/IPA).
- Mendukung **validasi schema JSON + 1x automatic repair retry** untuk menjaga keandalan output open-weight models (`qwen/qwen2.5-72b-instruct`, `nvidia/nemotron-nano-12b-v2-vl`).
- Nol *vendor lock-in*: berpindah dari NVIDIA NIM gratis ke provider berbayar saat *scale-up* cukup mengganti environment variable tanpa refactor aplikasi Flutter.

### C. Cost-Optimized Multimodal Pipeline
- **Voice Note:** Menggunakan on-device speech-to-text (`id_ID`) di Flutter sehingga biaya transkripsi server = Rp0 dan latency sangat rendah.
- **Scan Struk / QRIS:** Mengompresi gambar di sisi klien sebelum dikirim ke Vision model, serta memberlakukan kuota teaser Free (3x/bulan) langsung di sisi backend.

### D. Indonesian Payday Cycle & Executive Reporting
- Kalkulator siklus gajian deterministik (`PaydayCycleCalculator`) mendukung tanggal gajian kustom (1–28) dengan perpindahan lintas bulan/tahun yang teruji unit test.
- Fitur **Export PDF & RFC-4180 CSV** diproses langsung di perangkat menggunakan paket pure-Dart.

---

## 4. Resume Bullet Points (Siap Copy-Paste)
- Built **SakuChat**, a cross-platform conversational personal finance app (**Flutter, Riverpod, Supabase, NVIDIA NIM**) supporting multi-item Indonesian natural-language expense logging, on-device voice input, and receipt/QRIS vision parsing.
- Designed a **hybrid AI + deterministic PostgreSQL RPC architecture** inside Supabase Edge Functions with strict RLS and JSON schema auto-retry, eliminating LLM arithmetic hallucinations while keeping AI provider switching zero-refactor.
- Implemented custom **payday-cycle analytics**, interactive category donut charts, shareable *Money Wrapped* summaries, and client-side **PDF/CSV financial report export** gated by a freemium quota & billing abstraction.

---

## 5. Template Post LinkedIn (Siap Upload + Lampirkan Video Demo)

```text
Kebanyakan aplikasi keuangan gagal bukan karena fiturnya kurang — tapi karena kita malas ngisi form-nya setiap habis jajan kopi atau bayar parkir.

Jadi gue membangun SakuChat: aplikasi keuangan pribadi berbasis AI yang bisa diajak ngobrol, bukan cuma diisi.

Yang bisa dilakukan SakuChat:
💬 Ketik santai 1 kalimat ("kopi 28rb, parkir 3rb, makan 45k qris") → otomatis pecah jadi 3 transaksi terstruktur + bisa di-edit 1 tap.
🎙️ Voice Note bahasa Indonesia (on-device, cepat & hemat biaya server).
📷 Scan foto struk / screenshot QRIS via Vision AI.
📊 Tanya langsung ke data keuanganmu ("Aman nggak weekend ini beli sepatu 600rb?") dengan hitungan 100% akurat.
🔥 Pilih persona AI — termasuk Mode Roasting + kartu Money Wrapped yang bisa di-share.
📄 Export laporan rapi ke PDF & CSV berdasarkan siklus tanggal gajian.

Highlight arsitektur teknisnya:
• Frontend: Flutter (Riverpod, GoRouter, fl_chart)
• Backend: Supabase (PostgreSQL + Row Level Security + Deno Edge Functions)
• AI Layer: Provider-agnostic OpenAI-compatible orchestrator (menggunakan NVIDIA NIM untuk LLM & Vision) + JSON validator auto-retry
• Prinsip utama: LLM dilarang berhitung sendiri — semua agregasi saldo & persentase dihitung deterministik lewat PostgreSQL RPCs.

Feedback sangat terbuka! Menurut kalian, fitur apa lagi yang paling krusial untuk aplikasi personal finance di Indonesia?

#Flutter #Supabase #AI #BuildInPublic #MobileDevelopment #PersonalFinance
```
