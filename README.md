# Tel-U Control Mobile (Flutter)

Aplikasi *mobile* Android berbasis **Flutter** untuk ekosistem **Smart Campus Telkom University**, terintegrasi dengan backend REST API **Laravel** ([Tel-U Control Web](https://github.com/Mike1094/Tel-U-Control-Web-)). Aplikasi ini mendukung pelaporan kerusakan fasilitas kampus, pengelolaan barang hilang & temuan (*Lost & Found*), pemantauan status gerbang (*gate*) dan lalu lintas kampus, serta arsitektur ***offline-first*** dengan penyimpanan lokal SQLite.

---

## Tentang Proyek

**Tel-U Control Mobile** dibangun untuk mempermudah sivitas akademika dan petugas kampus dalam melaporkan serta memantau kondisi lingkungan kampus secara terpusat melalui perangkat *mobile*. Aplikasi menerapkan desain **Material 3** bernuansa merah khas Telkom University dengan dukungan tema adaptif (*Light & Dark Mode*), manajemen *state* berbasis **Cubit (`flutter_bloc`)**, serta sinkronisasi otomatis ke server produksi (`https://telucontrol.sikc.my.id/api/v1`) maupun server pengembangan lokal (*LAN*).

Peran pengguna (*Role-Based Access Control*) yang didukung oleh aplikasi:
- **`civitas` & `warga`** — Melaporkan kerusakan fasilitas beserta foto bukti, melihat status progres penanganan, serta menggunakan layanan *Lost & Found*, Status *Gate*, dan Info Kemacetan.
- **`satpam`** — Memantau *dashboard* kerusakan fasilitas, panel simulasi prioritas *Machine Learning* (SVM) & target *Service Level Agreement* (SLA), serta peringatan laporan darurat.
- **`admin`** — Mengakses *dashboard* monitoring kerusakan & simulasi SVM/SLA secara menyeluruh sekaligus membuat laporan baru.

---

## Fitur Utama

### 1. Autentikasi, RBAC, & Pengaturan API Dinamis
- **Autentikasi Akun & Sesi Persisten** melalui form login (Email dan Password) dengan penyimpanan token Bearer (Laravel Sanctum) secara persisten di SQLite (`LocalDb`) dan `SharedPreferences`.
- **Pengaturan Server API Runtime (`ApiSettingsDialog`)** yang dapat diubah langsung dari halaman login maupun menu Pengaturan:
  - **Production Server:** `https://telucontrol.sikc.my.id/api/v1` (Domain `telucontrol.sikc.my.id`)
  - **Local Development:** `http://192.168.0.100/tubes/public/api/v1` (*Localhost / LAN*) atau *custom URL* sesuai alamat IP server lokal.

### 2. Modul Pelaporan Kerusakan Fasilitas (Fokus Utama)
- **Tampilan Berbasis Peran (`LaporanListScreen`):**
  - **Civitas & Warga:** Daftar laporan kerusakan dengan ringkasan laporan aktif, status siklus tiket (`pending`, `validated`, `in_progress`, `completed`, `rejected`), buat/edit/hapus laporan, serta halaman detail.
  - **Admin & Satpam (`SatpamLaporanDashboardView`):** *Dashboard* monitoring yang **memisahkan data statistik laporan aktual MySQL** dari **8 tiket simulasi klasifikasi *Machine Learning* SVM (TF-IDF + *LinearSVC*)** dan pemantauan target **SLA** (`Critical` ≤ 4 jam, `High` ≤ 24 jam, `Medium` ≤ 48 jam, `Low` ≤ 72 jam) dengan chip filter `SvmFilterCubit`.
- **Unggah, Edit, & Pratinjau Foto Bukti:**
  - Ambil/pilih foto lewat kamera atau galeri (`ImagePickerField`) dengan pengunggahan *multipart* (`postMultipart` / `putMultipart`).
  - Pratinjau foto interaktif layar penuh dengan gestur *pinch-to-zoom* (`ImageZoomViewer`).

### 3. *Lost & Found* (Barang Hilang & Temuan)
- Tab terpisah untuk melihat **Semua**, **Barang Hilang**, dan **Barang Temuan**.
- Dukungan tambah, ubah, hapus data, beserta unggah dan pratinjau foto barang.

### 4. Status *Gate* & Info Kemacetan
- Pemantauan kondisi buka/tutup gerbang kampus (*Status Gate*) beserta status kepadatan lalu lintas sekitar gerbang secara terpusat (*Info Kemacetan*).

### 5. Arsitektur *Offline-First* & Sinkronisasi Otomatis
- **Basis Data Lokal SQLite (`LocalDb` v2):** Menyimpan cache data ke 6 tabel persisten (`session`, `settings`, `reports`, `lost_found`, `gates`, `traffic_updates`) lengkap dengan *fallback in-memory* untuk pengujian otomatis.
- **Cache Gambar Lokal (`OfflineImageCacheService`):** Foto laporan dan *Lost & Found* yang sudah diakses atau diunggah disimpan ke penyimpanan lokal agar tetap tampil dan dapat di-*zoom* saat perangkat tidak terhubung internet.
- **Pemantauan Koneksi Otomatis (`ConnectivityCubit`):** Memantau perubahan jaringan menggunakan `connectivity_plus`, langsung menampilkan data tersimpan tanpa pesan galat yang mengganggu ketika aplikasi dibuka dalam kondisi luring, dan otomatis melakukan sinkronisasi saat koneksi kembali *online*.

### 6. UI Material 3 & Mode Gelap Global
- Antarmuka *curved gradient header*, kartu metrik ringkas, serta indikator status koneksi (`StatusThemeBar`).
- Pengaturan **Light Mode / Dark Mode** global melalui `ThemeCubit` yang tersimpan di pengaturan lokal.

---

## Cara Kerja Aplikasi & Alur Sistem

```mermaid
flowchart TD
    A["Buka Aplikasi (main.dart)"] --> B["Inisialisasi ApiConfig, LocalDb SQLite v2, & ThemeCubit"]
    B --> C{"Sesi Tersimpan di SQLite?"}
    C -- Tidak --> D["Halaman Login / Pengaturan URL API"]
    D -->|"Login via REST API"| E["Simpan Token Sanctum & Profil ke LocalDb"]
    E --> F
    C -- Ya --> F["HomeScreen (4 Tab & Dashboard Layanan)"]

    F --> G{"Pantau Koneksi (ConnectivityCubit)"}
    G -- Online --> H["Sinkronisasi REST API → Simpan ke SQLite & Image Cache"]
    G -- Offline --> I["Muat Data & Foto Cache Lokal dari SQLite"]

    H --> J{"Routing Tab Kerusakan Berdasarkan Role"}
    I --> J
    J -- "Admin / Satpam" --> K["SatpamLaporanDashboardView (Statistik Aktual + Simulasi SVM/SLA)"]
    J -- "Civitas / Warga" --> L["Daftar, Detail, & CRUD Laporan + Upload Foto Multipart"]
    F --> M["Modul Lost & Found, Status Gate, Info Kemacetan, & Profil"]
```

### Rincian Alur Kerja

1. **Konfigurasi Server & Autentikasi:**
   Saat aplikasi dibuka, `ApiConfig.init()` memuat *base URL* API aktif dan `ThemeCubit` memuat tema tersimpan dari `LocalDb`. Jika belum ada sesi aktif, pengguna dapat memilih *endpoint* server (*Production* atau *Local LAN*) melalui dialog **Pengaturan API** lalu masuk dengan akun kampus (`POST /api/v1/login`). Token autentikasi dan profil pengguna langsung disimpan ke tabel `session`.

2. **Alur Pelaporan Kerusakan — Peran Civitas / Warga:**
   Pada tab **Kerusakan**, pengguna melihat ringkasan jumlah laporan serta daftar aduan dengan *badge* status (`Pending`, `Validated`, `In Progress`, `Completed`, `Rejected`). Pengguna dapat membuat laporan baru atau menyunting laporannya melalui `LaporanFormScreen` dengan melampirkan foto bukti via `ImagePickerField` (maksimal ukuran unggahan disesuaikan validasi backend), melihat detail laporan, serta memperbesar foto melalui `ImageZoomViewer`.

3. **Alur Monitoring & Simulasi SVM/SLA — Peran Admin / Satpam:**
   Ketika akun `admin` atau `satpam` membuka tab **Kerusakan**, `LaporanListScreen` otomatis mengarahkan tampilan ke `SatpamLaporanDashboardView`. Halaman ini menampilkan jumlah laporan aktual dari database secara terpisah dari 8 tiket simulasi `SvmMockClassifier` (4 kategori kerusakan dan 4 tingkat urgensi beserta tenggat SLA 4–72 jam) yang dapat difilter secara interaktif lewat `SvmFilterCubit`. Khusus peran `admin`, tersedia juga tombol **Buat Laporan** pada *dashboard*.

4. **Alur *Lost & Found*, Status *Gate*, & Info Kemacetan:**
   Melalui menu layanan di **Home** maupun tab **Lost & Found**, pengguna dapat memfilter barang hilang/temuan serta mengelola laporannya, atau membuka `StatusScreen` untuk memantau status buka/tutup gerbang kampus dan informasi kemacetan terkini.

5. **Mekanisme *Offline-First* & *Auto-Sync*:**
   Setiap pengambilan data daring dari `LaporanService`, `LostFoundService`, `GateService`, dan `TrafficService` selalu disimpan ke SQLite beserta pengunduhan gambar ke `OfflineImageCacheService`. Ketika perangkat kehilangan sinyal, aplikasi tetap menampilkan data dan foto terbaru yang tersimpan tanpa memunculkan notifikasi galat saat startup; begitu `ConnectivityCubit` mendeteksi internet kembali aktif, seluruh *Cubit* data melakukan sinkronisasi ulang secara otomatis (dan pengguna juga dapat memicu sinkronisasi manual lewat *pull-to-refresh* atau tombol *sync*).

---

## Teknologi yang Digunakan

| Komponen | Paket / Versi | Fungsi |
| :--- | :--- | :--- |
| Bahasa & SDK | Flutter / Dart SDK `^3.10.7` | Kerangka aplikasi lintas platform |
| State Management | `flutter_bloc ^9.1.1` | 9 *Cubit* (`AuthCubit`, `LaporanCubit`, `LostFoundCubit`, `StatusCubit`, `ThemeCubit`, `ConnectivityCubit`, `NavigationCubit`, `SettingsCubit`, `SvmFilterCubit`) |
| Basis Data Lokal | `sqflite ^2.4.2`, `path ^1.9.1`, `shared_preferences ^2.2.2` | Penyimpanan sesi, pengaturan, serta cache data & lokasi foto lokal |
| Jaringan & Sinkronisasi | `http ^1.2.0`, `connectivity_plus ^7.0.0` | Konsumsi REST API Laravel Sanctum & pemantauan status jaringan |
| Media & Utilitas | `image_picker ^1.0.7`, `cached_network_image ^3.3.1`, `intl ^0.20.2` | Ambil/unggah foto *multipart*, cache gambar jaringan, & format tanggal |

---

## Struktur Proyek

```text
lib/
├── main.dart                     # Entry point, inisialisasi DB/API/Tema, MultiBlocProvider & Auto-Sync
├── config/                       # ApiConfig (endpoint & URL switcher) & AppTheme (Light/Dark Material 3)
├── cubits/                       # 9 Cubit & State untuk autentikasi, tema, koneksi, laporan, lost&found, status, filter SVM
├── models/                       # Model data User, Laporan, LostFound, Gate, TrafficUpdate, SvmTicket
├── screens/                      # UI Auth, Home, Laporan (+ Dashboard Admin/Satpam), Lost & Found, Status Gate/Traffic, Profil, Pengaturan
├── services/                     # HTTP API services, SQLite LocalDb v2, OfflineImageCacheService, SvmMockClassifier
├── utils/                        # Helper UI & notifikasi
└── widgets/                      # Komponen UI ulang (CurvedGradientHeader, StatusThemeBar, ImagePickerField, ImageZoomViewer, dll.)

test/
├── cubits_offline_test.dart      # Uji Cubit mode offline-first & cache SQLite/gambar
├── satpam_svm_dashboard_test.dart# Uji dashboard monitoring Satpam/Admin & simulasi SVM
├── telu_redesign_ui_test.dart    # Uji konsistensi layout Material 3 & Light/Dark Mode
└── widget_test.dart              # Uji dasar aplikasi
```

---

## Cara Menjalankan & Pengujian

1. **Instalasi dependensi:**
   ```bash
   flutter pub get
   ```
2. **Menjalankan aplikasi pada emulator/perangkat Android:**
   ```bash
   flutter run
   ```
   > Pada layar login, ketuk tombol **Pengaturan API** jika ingin berpindah antara **Production Server** (`https://telucontrol.sikc.my.id/api/v1`) dan **Local Development** (*LAN*).
3. **Menjalankan analisis statis & pengujian otomatis:**
   ```bash
   flutter analyze --no-fatal-infos
   flutter test
   ```
