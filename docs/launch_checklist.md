# Launch Checklist & Privacy Policy Template — SakuChat

Dokumen ini berisi checklist produksi sebelum merilis SakuChat ke **Google Play Store (Closed Testing / Production)** dan **App Store**, plus template Privacy Policy yang wajib dicantumkan di Play Console.

---

## 1. Pre-Launch Technical Checklist

### A. Flutter & Native Config
- [ ] Jalankan `flutter create . --platforms=android,ios --org com.sakuchat`
- [ ] Tambahkan app icon & splash screen (paket `flutter_launcher_icons` + `flutter_native_splash`)
- [ ] Tambahkan izin di `android/app/src/main/AndroidManifest.xml`:
  - `android.permission.INTERNET`
  - `android.permission.CAMERA` (Scan Struk)
  - `android.permission.RECORD_AUDIO` (Voice Note)
- [ ] Tambahkan deskripsi izin di `ios/Runner/Info.plist`:
  - `NSCameraUsageDescription`
  - `NSPhotoLibraryUsageDescription`
  - `NSMicrophoneUsageDescription`
  - `NSSpeechRecognitionUsageDescription`
- [ ] Pastikan `flutter analyze` dan `flutter test` lulus tanpa error.

### B. Supabase & AI Gateway (NVIDIA NIM → Production)
- [ ] Push kedua migrasi SQL (`supabase db push`) dan verifikasi **RLS aktif** di semua tabel (`profiles`, `wallets`, `categories`, `transactions`, `budgets`, `chat_messages`).
- [ ] Set Supabase Secrets (`AI_BASE_URL`, `AI_API_KEY`, `AI_CHAT_MODEL`, `AI_VISION_MODEL`) dan deploy `ai-chat`.
- [ ] Tes 5 skenario end-to-end di HP fisik:
  1. Multi-item slang (`"kopi 28rb, parkir 3rb, makan 45k qris"`).
  2. Tanya insight (`"aman nggak beli sepatu 600rb?"`).
  3. Voice Note bahasa Indonesia (`id_ID`).
  4. Scan struk / screenshot QRIS (verifikasi kuota 3x/bulan untuk Free).
  5. Export PDF & CSV pada siklus gajian aktif.
- [ ] Siapkan provider berbayar / cadangan (OpenRouter / Groq / OpenAI / Gemini) di Supabase Secrets sebelum iklan atau trafik viral agar tidak terkena rate limit free tier NVIDIA NIM.

### C. Google Play Store Closed Testing (Akun Personal Baru)
- [ ] Buat keystore release Android & build `flutter build appbundle --release`.
- [ ] Rekrut minimal **12–20 beta tester** (dari audiens Episode 8 *build-in-public*) untuk uji coba tertutup selama **14 hari berturut-turut**.
- [ ] Siapkan aset Play Store: 5 screenshot HP (Chat, Interactive Card, Laporan Donut Chart, Mode Roasting + Wrapped, Paywall), feature graphic `1024x500`, dan link Privacy Policy publik.

---

## 2. Template Privacy Policy (Wajib untuk Play Console)

Salin ke halaman web publik (misal Notion public page / GitHub Pages) lalu tempel URL-nya di Play Console:

> **Kebijakan Privasi SakuChat**
> *Terakhir diperbarui: [Tanggal]*
>
> SakuChat menghargai privasi data keuangan Anda. Kebijakan ini menjelaskan bagaimana kami mengumpulkan, menggunakan, dan melindungi informasi Anda.
>
> **1. Data yang Kami Kumpulkan**
> - **Informasi Akun:** Alamat email dan nama panggilan saat Anda membuat akun untuk sinkronisasi cloud.
> - **Data Pencatatan Keuangan:** Pesan chat pencatatan pengeluaran/pemasukan, kategori, nama dompet, nominal transaksi, dan target budget yang Anda masukkan.
> - **Input Opsional (Kamera & Mikrofon):** Foto struk/screenshot transaksi hanya diproses saat Anda memilih fitur Scan Struk. Input suara diproses menggunakan pengenalan suara bawaan perangkat untuk mengubah suara menjadi teks.
>
> **2. Cara Kami Menggunakan Data**
> - Menyediakan pencatatan otomatis, laporan keuangan, dan jawaban asisten AI sesuai data Anda.
> - Seluruh data disimpan dengan isolasi akses per pengguna (*Row Level Security*) sehingga hanya akun Anda yang dapat mengaksesnya.
> - Kami **tidak menjual** data pribadi atau data transaksi keuangan Anda kepada pihak ketiga.
>
> **3. Pemrosesan AI Pihak Ketiga**
> - Teks chat dan foto struk yang Anda kirimkan diproses melalui penyedia inferensi AI kami secara terenkripsi (HTTPS) semata-mata untuk mengekstrak transaksi dan memberikan ringkasan keuangan.
>
> **4. Hak & Penghapusan Data**
> - Anda dapat mengedit atau menghapus transaksi kapan saja langsung di dalam aplikasi.
> - Untuk permintaan penghapusan akun beserta seluruh data permanen, hubungi kami di **[email-kamu@domain.com]**.
>
> **5. Disclaimer Keuangan**
> - SakuChat adalah alat bantu pencatatan dan ringkasan pengeluaran pribadi, bukan penasihat keuangan, pajak, atau investasi berlisensi.
