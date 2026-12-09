# PilihYuk Mobile

> Bandingkan gizi dan jejak lingkungan sebelum pilih satu.

Aplikasi Flutter untuk Proyek Akhir Semester Pemrograman Berbasis Platform (CSGE602022), Fasilkom UI, Gasal 2026/2027. Kelompok 4, Kelas B, sub-tema Sustainable Food & Diet.

- Situs web (PWS): https://ahmad-rizki53-pilihyuk.pws.cs.ui.ac.id/
- Repositori situs web: https://github.com/PBP-Kelompok-B4/PilihYuk
- Desain Figma (halaman Wireframe Mobile): https://www.figma.com/design/6CwhelVNc1lJ9XWB4OnYlc/Wireframe?m=auto&t=CVl65mv1cAQ71x4E-6
- Video promosi (situs web dan aplikasi mobile): https://drive.google.com/file/d/16_UGPnkcrFdcG_KN7Bufe8031UHLZgWn/view
- APK: [rilis terbaru](https://github.com/PBP-Kelompok-B4/PilihYuk-Mobile/releases/latest) (semua rilis ada di https://github.com/PBP-Kelompok-B4/PilihYuk-Mobile/releases)

## Anggota

| Nama | NPM | Modul |
|------|-----|-------|
| Yasmin | 2506606124 | Katalog Produk |
| Ahmad Rizki Daffaa | 2506543640 | Shelf dan Tabel Pembanding, Akun |
| Rafael Arlen Wijanarko | 2506613514 | Rekomendasi Komunitas |
| Muhammad Rayyan Basalamah | 2406496372 | Antrean Data |
| Jonathan Sebastian Sindhu | 2506619650 | Preferensi Nutrisi dan Riwayat Keputusan |

## Tentang aplikasi

Di depan rak minimarket, orang memilih satu dari beberapa produk yang mirip dalam hitungan detik. PilihYuk menaruh gizi dan dampak lingkungan produk-produk itu dalam satu tabel supaya pilihannya bisa dibandingkan.

Unit kerjanya adalah shelf: kumpulan produk yang saling menggantikan, misalnya "mi instan goreng di minimarket". Pengguna membuat shelf, mencentang hingga 4 produk, lalu melihat tabel pembanding dengan Nutri-Score, Green-Score, NOVA dan gizi per 100 g. Nilai terbaik di tiap baris disorot. Data produk berasal dari [Open Food Facts](https://world.openfoodfacts.org/).

Aplikasi ini versi ponsel dari situs web PilihYuk. Semua data tetap di situs web, jadi perubahan dari aplikasi langsung terlihat di situs dan sebaliknya.

## Modul

Tiap anggota membuat endpoint Django REST Framework di repositori situs web dan halaman Flutter yang memakainya di sini.

| Modul | Pengerjaan | Halaman Flutter | Endpoint |
|-------|------------|-----------------|----------|
| Katalog Produk | Yasmin | Daftar dan cari produk, detail, lookup barcode, tambah manual, riwayat lihat | `/api/v1/products/` |
| Shelf dan Tabel Pembanding | Ahmad Rizki Daffaa | Shelf publik dan Shelf Saya, buat, ubah dan hapus shelf, tambah dan keluarkan produk, tabel pembanding, simpan shelf | `/api/v1/shelves/` |
| Rekomendasi Komunitas | Rafael Arlen Wijanarko | Daftar dengan filter dan urutan, detail, usulan, suara, ubah dan hapus | `/api/v1/recommendations/` |
| Antrean Data | Muhammad Rayyan Basalamah | Antrean kontribusi, ajukan koreksi, koreksi saya, antrean dan tinjauan kurator | `/api/v1/corrections/` |
| Preferensi dan Keputusan | Jonathan Sebastian Sindhu | Atur preferensi, pratinjau urutan, riwayat keputusan | `/api/v1/preferences/` |
| Akun (bersama) | Ahmad Rizki Daffaa | Masuk, daftar, keluar, halaman Akun (ubah nama dan email, ganti password, tautan aktivitas, logout), drawer navigasi (menu Figma dengan inisial dan nama tampilan, tanpa email), tata letak auth bersama dan toast | `/api/v1/auth/` (`login/`, `register/`, `logout/`, `me/`, `password-reset/`, `profile/`, `password/`) |

Modul saling terhubung. Tabel pembanding mengikuti preferensi pengguna (modul 5), tombol "Pilih ini" mencatat keputusan ke riwayat (modul 5), dan sel "Tidak diketahui" membuka form koreksi (modul 4).

## Peran pengguna

| Peran | Yang bisa dilakukan |
|-------|---------------------|
| Pengunjung | Melihat katalog, shelf publik, tabel pembanding dan rekomendasi |
| Pengguna terdaftar | Ditambah mengelola shelf, memberi rekomendasi dan suara, mengajukan koreksi, mengatur preferensi, dan mencatat keputusan |
| Kurator | Meninjau koreksi data (setujui atau tolak) dan menyunting produk |

## Alur data

1. Setiap app Django punya `serializers.py`, `api_views.py` dan `api_urls.py`. Semua endpoint ada di bawah `/api/v1/` di PWS.
2. Aplikasi memakai `CookieRequest` dari [`pbp_django_auth`](https://pub.dev/packages/pbp_django_auth), yang dibagikan ke semua halaman lewat `Provider`.
3. Saat masuk, aplikasi mengirim email dan password ke `/api/v1/auth/login/`. Django memeriksanya dengan form yang sama dengan situs web, termasuk batas percobaan gagal, lalu membuat sesi. `CookieRequest` menyimpan cookie sesi untuk permintaan berikutnya.
4. Halaman membaca data dengan `request.get` dan menulis (POST, PUT, PATCH, DELETE) dengan `sendJson` dari `lib/api.dart`, yang menyertakan token CSRF. Semua panggilan asinkron.
5. JSON balasan diubah menjadi model Dart di `lib/models/`, lalu ditampilkan.

## Menjalankan

```bash
flutter pub get
flutter run
```

Aplikasi memanggil PWS secara bawaan. Untuk server Django lokal dari emulator Android:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Untuk Chrome dengan server Django lokal (`python manage.py runserver` di repo web):

```bash
flutter run -d chrome --web-hostname localhost --web-port 8080 --dart-define=API_BASE_URL=http://localhost:8000
```

Port 8080 dan hostname `localhost` wajib, karena server lokal hanya menerima permintaan browser dari `http://localhost:8080`. Argumen `--dart-define` harus bernama `API_BASE_URL`; nama lain diabaikan dan aplikasi memanggil PWS.

Aplikasi dibuka di halaman Shelf sampai halaman Beranda (Figma 02, modul Katalog) dibuat.

Tes unit dan widget: `flutter test` (200 tes). Tes end-to-end (`integration_test/app_test.dart`) menjalankan aplikasi di emulator Android terhadap server Django lokal: membuka Shelf dari drawer, masuk, membuka shelf publik, lalu membuat shelf. Server perlu akun `tamu@example.com` (password `rahasia123`) dan shelf publik "Teh kemasan e2e" berisi "Teh Manis A" dan "Teh Tawar B". Jalankan `python manage.py runserver` di repo web, nyalakan emulator, lalu:

```bash
flutter test integration_test/app_test.dart -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

## APK

```bash
flutter build apk --release
```

Hasilnya di `build/app/outputs/flutter-apk/app-release.apk`. GitHub Actions (`.github/workflows/build.yml`) menjalankan analisis, tes, dan build APK pada setiap push ke `main`. APK-nya tersedia sebagai artifact run, dan bila versi di `pubspec.yaml` belum pernah dirilis, workflow otomatis membuat rilis GitHub `v<versi>` berisi APK itu (versi yang sudah dirilis dilewati) (rilis `v1.0.0` memakai APK dari Bitrise, `v1.0.1` dan `v1.0.2` dibuat lokal). Font Inter dimuat lewat paket `google_fonts`, jadi font diunduh saat aplikasi pertama kali dibuka.

## Alur Git

- `main`: versi stabil, sumber APK.
- `dev`: tempat semua modul digabung lewat pull request.
- Branch per modul (`product_catalog`, `shelves`, `recommendations`, `data_correction`, `preferences`) dibuat dari `main`, lalu pull request ke `dev`.
- Tiap anggota hanya mengubah `lib/screens/<modul>/` dan `lib/models/<modul>.dart` miliknya. `main.dart`, `config.dart` dan `widgets/left_drawer.dart` dipegang Ahmad Rizki Daffaa.


## AI Disclosure

### Yasmin

Saya memakai Claude Code (model Claude Opus 5.5) untuk membantu menulis dan mengubah kode, menjalankan perintah, dan merapikan dokumen. Cakupannya Modul 1 (katalog produk) di aplikasi mobile: perbaikan pengiriman CSRF untuk lookup, tambah, sunting, dan hapus produk, penggabungan branch katalog dengan `dev` di worktree terpisah, halaman Beranda, penanganan galat, tampilan tag dan kontributor, status daftar dan filter, serta `MODULE1.md` dan tes regresinya. Figma MCP saya pakai untuk membaca frame "02 · Mobile Home" supaya Beranda mengikuti desain, dengan `templates/index.html` dan `.ai/HANDOFF.md` di repositori web sebagai acuan pendukung.

Sebelum AI mengubah kode, saya membagi pekerjaan menjadi fase bertahap (T1 sampai T11) dan memberi batasan tertulis di setiap fase. AI tidak boleh menjalankan `git add`, commit, push, membuat PR, atau deployment, tidak boleh mengubah repositori backend, dan tidak boleh menulis ke PWS. Pengujian penulisan data hanya dijalankan ke server Django lokal di `127.0.0.1` dengan database sementara. Transport CSRF yang sudah diperbaiki (Referer, X-CSRFToken, body form, tanpa mengikuti redirect, token baru untuk setiap penulisan) tidak boleh diubah, dan cookie sesi, password, serta token tidak boleh dicatat ke log. Setiap fase saya minta ditutup dengan `flutter analyze`, tes, build APK debug, dan tinjauan diff sebelum saya commit sendiri.

Beberapa hasil AI salah atau tidak sesuai, dan saya minta diperbaiki. Untuk dropdown Nutri-Score dan Green-Score, AI awalnya mengganti nilai di luar daftar menjadi `unknown`. Akibatnya, menyunting field lain akan menimpa data produk diam-diam. Saya meminta nilai tersimpan dipertahankan sebagai pilihan tambahan dan dibuktikan dengan tes. Tes tambahan itu sekaligus menemukan galat `setState` yang mengembalikan Future di halaman detail setelah produk disunting. Dokumentasi lama masih menyebut `BASE_URL` padahal tim sudah memakai `API_BASE_URL`, dan klaim bahwa PWS mengembalikan 404 belum diperiksa ulang. Keduanya saya minta diperbarui tanpa mengklaim verifikasi yang tidak dilakukan. Tes widget dari `dev` juga sempat gagal karena data tiruan belum memuat `num_pages` untuk halaman Shelf.

Tampilan Beranda paling banyak butuh arahan manual. Ikon lucide diganti ikon Material karena proyek tidak memakai `flutter_svg`, font Inter tidak ditambahkan, dan tabel pembanding memakai `ComparisonTable` milik Modul 2 alih-alih tabel baru. Penyimpangan ini saya catat di `MODULE1.md`.

Atas permintaan PM, saya meminta AI mengubah `home:` di `lib/main.dart` menjadi Beranda. File itu dipegang Ahmad Rizki Daffaa, dan perilaku "Ingat saya" serta Provider CookieRequest dari `dev` tidak diubah. Beranda memakai model, `ComparisonTable`, `ShelfDetailPage`, dan `ShelvesPage` dari Modul 2 tanpa mengubahnya. Drawer belum memiliki entri Beranda dan logout masih kembali ke halaman Shelf. Keduanya tidak saya ubah dan perlu diputuskan pemilik drawer.

Secara keseluruhan AI sangat membantu untuk transport HTTP, penanganan galat, tes, dan dokumentasi. Hasilnya tetap saya periksa sendiri, terutama bagian yang bisa menimpa data atau mengklaim sesuatu sudah diuji. Kamera dan izin di ponsel Android sungguhan, tampilan Beranda di perangkat, dan seluruh perilaku terhadap PWS tidak bisa dicek AI, dan saya catat sebagai butir terbuka.

### Ahmad Rizki Daffaa

Saya memakai Claude Code (model Claude Sonnet 5.5) untuk membantu menulis dan mengubah kode Flutter dan Django, menjalankan tes dan perintah, membaca frame Figma lewat Figma MCP, dan merapikan dokumen. Cakupannya modul Shelf di aplikasi (daftar publik dan Shelf Saya, form, detail, tabel pembanding, pemilih produk), API auth dan profil di Django (`login/`, `register/`, `logout/`, `me/`, `password-reset/`, `profile/`, `password/`), halaman Akun, drawer, tata letak auth bersama, toast dan sheet, font Inter lewat `google_fonts`, perbaikan hasil audit terhadap Figma, build APK lokal dan rilis GitHub, serta README dan berkas handoff.

Sebelum AI mengubah kode, saya memberinya konteks tertulis: PRD, handoff, timeline, dan aturan kerja saya. Aturan itu melarang AI menambahkan baris Co-Authored-By, mendorong ke `main`, menggabungkan PR, atau memicu build Bitrise tanpa saya minta. Saya memintanya menunjukkan rencana dan temuan audit lebih dulu sebelum menulis, dan batas kepemilikan berkas tiap anggota saya tetapkan sendiri. Setiap perubahan di berkas anggota lain saya minta secara eksplisit, misalnya urutan bawaan rekomendasi, judul Antrean Data, dan navbar Beranda, dan pemiliknya perlu diberi tahu. Tes widget, `flutter analyze`, dan tes Django dijalankan sebelum commit.

Beberapa hasil AI salah atau kurang, dan saya yang menemukannya. Halaman Akun pertama kali hanya berisi kotak nama, padahal situs punya halaman profil lengkap. AI baru membuat ubah data, ganti password, tautan aktivitas, dan logout setelah saya menegur bahwa semua fitur situs harus ada di aplikasi, dan API profilnya baru ada setelah itu. Drawer menampilkan nama palsu "Pengguna" untuk akun tanpa nama tampilan. Halaman Daftar tidak punya drawer, dan "Masuk" dari Daftar memanggil `pop` pada satu-satunya halaman sehingga layar menjadi hitam. AI menulis versi aplikasi sebagai `1.0.0+1`, dan menyatakan rilis belum ada padahal APK sudah saya letakkan di folder, jadi hasilnya harus saya periksa lewat metadata berkas. Beberapa butir juga sempat salah dilabeli "dilewati karena backend". Semuanya diperbaiki setelah saya tunjukkan.

Tampilan paling banyak butuh arahan manual, terutama posisi ikon burger, ikon tutup yang berlebih, dan kecocokan dengan Figma. Saya menguji APK di ponsel sendiri. AI tidak bisa menjalankan aplikasi di perangkat sungguhan, dan uji emulator hanya dipakai bila saya minta. Build rilis dibuat di komputer saya dengan kunci debug, sehingga ponsel yang memakai APK dari Bitrise mungkin perlu uninstall dulu. Secara keseluruhan AI mempercepat pekerjaan berulang dan penulisan tes, tetapi hasilnya saya periksa sendiri sebelum dirilis.

### Rafael Arlen Wijanarko


### Muhammad Rayyan Basalamah

Saya memakai Claude dari Anthropic (model Claude Opus 5.5) untuk membantu membuat halaman Modul 4 di Flutter: Antrean Data, Lengkapi Data, Pengajuan Saya, detail pengajuan, ubah usulan yang masih pending, serta Moderasi dan Review untuk kurator. AI juga membantu menulis model `lib/models/data_correction.dart`, pemanggilan API di `correction_api.dart`, dan tes `data_correction_*_test.dart` (115 tes saat pemeriksaan akhir). Wireframe mobile dibaca lewat Figma MCP.

Pekerjaan saya bagi per tahap dengan aturan tertulis di awal. AI hanya boleh mengubah `lib/screens/data_correction/`, `lib/models/data_correction.dart`, dan tes data_correction, serta harus bertanya sebelum menambah paket. Setiap perubahan ditampilkan lengkap di chat, lalu saya tempel sendiri dan saya cek dengan `flutter analyze`, `dart format`, `flutter test`, dan uji manual di emulator Android terhadap PWS. AI tidak boleh menyatakan tes lulus sebelum saya mengirim hasilnya.

Beberapa hasil AI perlu diperbaiki. AI juga sempat mencoba memasang alat formatter tanpa izin, dan langkah itu ditolak. AI menilai tampilan sudah sesuai Figma padahal judul, kartu panduan kontribusi, dan bilah frekuensi shelf belum ada. Bagian itu kemudian dirapikan Daffaa pada 9 Desember, bersama `withCredentials` agar sesi terkirim saat aplikasi berjalan di Chrome, dan perubahannya sudah saya periksa. Saya tetap bertanggung jawab untuk memahami kode ini dan menjelaskannya saat demo.

### Jonathan Sebastian Sindhu

Saya menggunakan Codex di VS Code untuk membantu pengembangan Modul 5 di Flutter. Cakupannya meliputi model Dart dan klien API, halaman Preferensi Nutrisi dan pratinjau urutan produk, serta Riwayat Keputusan untuk membuat keputusan, menyunting catatan, memfilter, menghapus massal, dan mengekspor CSV. Codex juga membantu menghubungkan Riwayat ke detail produk dan shelf, menyesuaikan drawer, serta menulis dan menjalankan tes widget.

Saya membagi pekerjaan menjadi fitur minimum untuk Checkpoint 1 dan fitur final. Saya memberikan wireframe Figma, contoh dari modul Shelf dan situs Django, Tutorial 8 dan 9, serta rubrik penilaian. Saya meminta Codex mengikuti pola kode tutorial ketika tersedia, mempertahankan nama kelas halaman, dan membatasi perubahan pada modul saya. Saya memberi arahan tersendiri saat navigasi Riwayat perlu ditambahkan ke drawer bersama, lalu meminta perubahan dari `dev` diperiksa sebelum commit. Codex membuat commit lokal setelah saya minta. Push dan pengelolaan PR saya lakukan sendiri.

Saat meninjau hasilnya, saya meminta beberapa koreksi konkret. Ekspor CSV awal hanya menyalin isi ke clipboard. Saya meminta file CSV yang benar-benar bisa disimpan. Saya juga menetapkan judul kartu riwayat memakai nama shelf atau “Tidak diketahui” ketika shelf tidak tersedia. Untuk formulir, saya merujuk urutan di situs web: produk, shelf opsional, lalu catatan opsional. Setelah melihat alur filter, saya meminta dua kolom tanggal langsung di panel dan pintasan filter turun ke baris berikutnya saat layar sempit.

Layar merah pada Riwayat Keputusan menunjukkan keterbatasan tes awal. Diagnosis pertama belum menemukan penyebabnya. Saya mengirim tangkapan layar dan stack trace dari emulator, yang menunjukkan kolom pencarian membaca status buka-tutup panel sebagai posisi gulir. Codex mereproduksi galat itu dengan tes regresi dan memberi kolom pencarian `PageStorageKey` tersendiri. Pemeriksaan ini menunjukkan pentingnya mencoba alur di emulator dan membawa pesan exception pertama saat sebuah masalah belum muncul di tes otomatis.

Pada verifikasi sebelum commit mobile, `flutter analyze` selesai tanpa temuan dan 197 tes Flutter lulus. Tes mencakup navigasi drawer, filter riwayat pada layar sempit, regresi layar merah, dan pemulihan pratinjau setelah permintaan gagal. Tes widget memakai respons simulasi untuk skenario tersebut. Verifikasi akun yang login, penyimpanan data di PWS, dan hasil unduhan CSV di perangkat tetap perlu diperiksa melalui alur aplikasi. Saya bertanggung jawab atas peninjauan hasil dan penjelasan kode saat demo.

Log Obrolan / Riwayat: [Tautan log chat atau ringkasan obrolan](https://chatgpt.com/s/cx_6b1978e274d0819184a2268e04d8f47e)
