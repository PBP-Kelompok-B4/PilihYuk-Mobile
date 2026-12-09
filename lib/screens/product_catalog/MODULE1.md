# Katalog Produk: status integrasi

Flutter menggunakan DRF dengan SessionAuthentication. Adapter DRF meneruskan permintaan form ke aturan katalog Django yang juga dipakai situs web. Detail merekam satu ProductView untuk setiap GET oleh pengguna masuk.

| Rute | Metode | Parameter / body | Akses | Respons |
| --- | --- | --- | --- | --- |
| `/api/v1/products/` | GET | `q`, `category`, `brand`, `origin`, `nutrition_grade`, `halal=1`, `page` | publik | `count`, `page`, `page_size`, `results` |
| `/api/v1/products/filters/` | GET | - | publik | pilihan kategori, merek, asal, skor gizi |
| `/api/v1/products/<id>/` | GET | - | publik | produk, rekomendasi; mencatat tampilan untuk pengguna masuk |
| `/api/v1/products/lookup/` | GET, POST | `barcode` | login | produk atau error lookup 400/404/422/429/502/503 |
| `/api/v1/products/manual/` | GET, POST | field `ManualProductForm` | login | produk 201 atau validasi 400 |
| `/api/v1/products/<id>/edit/` | GET, POST | field `ManualProductForm` | pemilik/kurator | produk atau 403/400 |
| `/api/v1/products/<id>/delete/` | POST | - | pemilik | `deleted`, `id` atau 403/409 |
| `/api/v1/products/history/` | GET | `page` | login | `count`, `page`, `page_size`, `results` |

GET /api/v1/products/csrf/ mengembalikan token bertopeng dan menetapkan cookie melalui middleware Django. Flutter mengirim token di csrfmiddlewaretoken pada setiap POST form menggunakan CookieRequest yang sama dengan login. CookieRequest mendekode JSON tanpa mengekspos status HTTP. Pesan validasi berasal dari error.message dan fields. Django mengembalikan 403 bila pemeriksaan CSRF gagal.

API auth tim ada pada commit 5ad4686 di origin/dev dan origin/main. Integrasikan rute produk dengan branch tersebut sebelum deployment. Pada browser gunakan origin yang sama, atau konfigurasi CORS dengan kredensial dan CSRF_TRUSTED_ORIGINS untuk origin frontend yang tepat. Emulator Android memakai flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000. Browser lokal memakai http://localhost:8000 dan ponsel fisik memakai alamat LAN server.

Katalog menyediakan lookup barcode, tambah manual, sunting, konfirmasi hapus, dan riwayat berhalaman. Django memutuskan izin pada setiap mutasi. Paket mobile_scanner 7.5.0 menangani kamera Android dan iOS. Android menggabungkan izin kamera dari manifest plugin. Info.plist menyediakan alasan penggunaan kamera pada iOS. Platform lain menggunakan input barcode manual. pubspec.yaml, lockfile dan registrasi plugin macOS mencatat dependensi. test/widget_test.dart memakai sesi tiruan supaya tes navigasi selesai tanpa jaringan.

## Hasil integrasi lokal

Kedua remote telah di-fetch. Pada snapshot web origin/dev 343de32 dan origin/main cbfb25e, accounts/api_views.py berasal dari 5ad4686. Auth menerima POST form dan login mengembalikan status, message, display_name, dan is_staff. CookieRequest native menyimpan cookie sesi, sedangkan di web browser mengelola cookie melalui withCredentials. Modul mengambil token CSRF bertopeng sebelum setiap mutasi. Origin/dev memasang SessionMiddleware, CsrfViewMiddleware dan AuthenticationMiddleware. Origin produksi tercantum di CSRF_TRUSTED_ORIGINS. Konfigurasi ini belum mengizinkan akses browser lintas origin melalui CORS. Gunakan origin yang sama untuk browser. Untuk emulator, sertakan host pengembangan 10.0.2.2 pada ALLOWED_HOSTS konfigurasi lokal.

Origin/dev sudah memasang DRF dan menyertakan product_catalog.api_urls. Pada integrasi, gunakan rute tim yang sudah ada satu kali. Deklarasi dependensi DRF juga sudah tersedia di dev. Gabungkan implementasi api_urls katalog ke modul kosong yang dirujuk rute tersebut. Di mobile, pertahankan dependensi tim dari dev beserta mobile_scanner dan url_launcher untuk kamera serta tautan atribusi OFF. Registrant platform dihasilkan Flutter.

Tujuh tes Flutter mencakup respons pencarian usang, filter gabungan, paginasi, barcode, izin, pembatalan hapus, model, dan navigasi. Tes terpisah menjalankan CookieRequest asli lewat HTTP dengan penyimpanan preferensi tiruan pada DB SQLite sementara. Login, token CSRF, pembuatan produk, detail, riwayat, edit, soft delete, logout, dan 401 setelah logout berhasil. Empat tes Django pada salinan integrasi lulus. Suite katalog menjalankan 128 tes dengan 127 lulus dan satu dilewati.

Untuk mengulang tes sesi, jalankan salinan backend integrasi dengan DB sementara pada 127.0.0.1:18763. Buat akun lokal catalog-local dengan password uji LocalTest421 di salinan tersebut. Jalankan flutter test --dart-define=API_BASE_URL=http://127.0.0.1:18763 tool/local_session_test.dart. Tes hanya menerima alamat loopback itu.

Lookup sukses mengembalikan produk dengan created untuk membedakan entri baru dan entri yang sudah ada. Detail dan katalog dapat dibuka tamu. Lookup, formulir dan riwayat memerlukan sesi. Django menerapkan aturan pemilik dan kurator. Kamera fisik, izin perangkat, dan PWS belum diverifikasi.
Suite regresi Django penuh menjalankan 528 tes: 521 lulus, 7 dilewati. Flutter analyze selesai tanpa temuan dan build web berhasil. Android CLI memasang NDK 28.2.13676358 untuk build debug.
Build APK debug berhasil dan menghasilkan build/app/outputs/flutter-apk/app-debug.apk (173501896 byte).

## Pengajuan deployment PWS — 30 November 2026

Commit backend 7c00881c193358d3efbf453461784aed02987554 sudah di-push ke product_catalog. [PR #23 ke dev](https://github.com/PBP-Kelompok-B4/PilihYuk/pull/23) terbuka, tanpa konflik, menunggu review. Basis dev 5be8047 dan main 22ecc8b memiliki isi tree yang sama saat pemeriksaan. Enam file katalog masuk PR. Pemeriksaan Django lulus, makemigrations --check tidak menemukan perubahan, dan 635 dari 642 tes regresi lulus dengan tujuh dilewati. Workflow deploy.yml dipicu oleh push ke main. Belum ada deployment dari commit ini.

PWS mengembalikan 200 untuk /katalog/, 404 untuk /api/v1/products/, dan 405 pada GET ke ketiga endpoint auth yang menerima POST. Build Flutter dengan API_BASE_URL bawaan dibuka di Chrome headless. Flutter terpasang pada halaman, tetapi GET katalog dari origin loopback diblokir karena respons tidak memiliki Access-Control-Allow-Origin. Detail, pencarian, filter dan paginasi produksi masih menunggu deployment. Untuk hosting web lintas origin, tetapkan origin frontend yang disetujui tim dan uji respons berkredensial setelah deployment. Untuk hosting satu origin, uji dari origin PWS.
