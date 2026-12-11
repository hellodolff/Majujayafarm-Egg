# Majujayafarm-Egg — starter SaaS peternakan layer

Dashboard Tailwind CSS + Plus Jakarta Sans, sidebar ringan putih, Rust API (`/api/farm`), Supabase Auth/Postgres, dan Vercel. Source hasil penyesuaian ada di `public/index.html`.

## Production

- URL: https://majujayafarm-egg.vercel.app
- Project Vercel: `astrodolf/majujayafarm-egg`
- Supabase project: `majujayafarm-egg` (`aoxmqknhldqpalekmyby`)
- Environment Production: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`
- Supabase Auth: Email aktif, pendaftaran baru aktif, anonymous sign-in **mati**, konfirmasi email **nonaktif** (agar pendaftaran langsung bisa masuk; batas kirim email Supabase tidak menghalangi). Site URL: `https://majujayafarm-egg.vercel.app`.
- Database: tabel relasional per peruntukan — `farm_settings`, `production_logs`, `sales_logs`, `health_logs`, `expense_logs`, dan `feed_logs` — dengan RLS per `owner_id`. Aplikasi menyimpan/mengedit/menghapus lewat RPC `public.sync_farm_data()` (satu transaksi). Tabel `farm_state` JSONB lama dipertahankan hanya sebagai arsip setelah migrasi; aplikasi baru tidak menulisnya sebagai sumber data. Migration: `relational-migration.sql` atau `supabase/migrations/202612111200_relational_farm.sql`.
- Build: `npm run build` menulis `public/config.js` dari environment, lalu Vercel mengeluarkan `public/`. Aplikasi memakai Supabase REST/RPC langsung; Rust API `api/farm` tetap dibangun untuk kompatibilitas lama dan tidak jadi jalur utama.

## Alur aplikasi

1. Pengguna masuk dengan akun Supabase Auth.
2. Input panen menambah stok telur dalam kg, bisa juga per peti 10 kg.
3. Penjualan mencatat peti 10 kg atau eceran per kg, dengan harga per peti atau per kg (pilih saat transaksi), lalu menghitung omzet dan stok. Dashboard **Pendapatan Penjualan** menampilkan riwayat per tanggal dengan Edit/Hapus. Satu tanggal hanya satu catatan; menimpanya akan menanyakan konfirmasi.
4. Kesehatan mencatat ayam sakit dan mortalitas.
5. Catat pakan harian: pilih tanggal, jenis **Tambah (stok)** atau **Kurang (konsumsi)**, lalu masukkan berat dalam kg. Dashboard menampilkan pakan masuk/keluar tanggal terpilih dan stok berjalan seluruh data.
6. Pengeluaran dicatat per tanggal dan kategori.
7. Ringkasan arus kas bulan terpilih = omzet penjualan − pengeluaran yang tercatat. Ini bukan laba akuntansi; biaya yang belum dicatat tidak ikut dihitung.
8. Data disimpan ke tabel relasional melalui RPC `sync_farm_data` (settings + semua log dalam satu transaksi). Setiap perubahan juga dicache lokal. Tombol **Kelola Data** membuka seluruh data per kategori dengan **Edit** dan **Hapus**; edit memuat formulir yang sesuai, hapus meminta konfirmasi lalu langsung menghitung ulang stok/omzet. Jam tampilan memakai WIB.

## Tema

Tombol bulan di kanan atas memindahkan tampilan antara mode terang dan gelap. Pilihan tema disimpan di `localStorage` dan dibaca saat halaman dibuka agar tidak ada flash warna.

## Pendapatan

Omzet penjualan berasal dari menu **3. Input Penjualan**, bukan dari pengeluaran. Pilih **Peti 10 kg** atau **Eceran (KG)**, masukkan jumlah, lalu pilih harga per peti atau per kg. Untuk peti, harga per peti dihitung `jumlah × harga`; harga per kg dihitung `jumlah × 10 × harga`. Untuk eceran, omzet = `kg × harga per kg`. Hasilnya disimpan sebagai `kg` dan `revenue` pada `salesLogs[date]`.

Dashboard bagian **Pendapatan Penjualan** menampilkan total omzet semua data, total berat terjual (kg), total peti 10 kg, jumlah tanggal jual, omzet tanggal terpilih, dan tabel riwayat. Kolom riwayat menunjukkan jenis, jumlah, berat, harga, dan omzet. Tombol **Edit** memuat data tanggal itu ke formulir; simpan akan menggantikan catatan tanggal tersebut. **Hapus** menghapus catatan dan langsung mengubah omzet serta stok. Ringkasan arus kas dan PDF memakai data `salesLogs` yang sama.

Catatan: satu tanggal hanya satu catatan penjualan. Menyimpan ulang pada tanggal yang sama akan menimpa catatan lama setelah konfirmasi, bukan menambahkan. Kalau butuh beberapa transaksi pada satu hari, tabel `salesLogs` perlu diubah menjadi daftar transaksi.

## Kelola Data (Edit & Hapus)

Tombol **Kelola Data** di sidebar membuka modal per kategori: Panen, Kesehatan, Penjualan, Pengeluaran, dan Pakan. Setiap baris memiliki **Edit** dan **Hapus**.

- **Edit** memuat data ke formulir yang sesuai; tombol simpan berubah menjadi **Update**, ada banner penanda edit, dan tombol **Batal** membatalkan. Perubahan pada tanggal yang sama menggantikan catatan, bukan menambah baris.
- **Hapus** meminta konfirmasi. Untuk panen, agregat harian dihitung ulang dari `production_logs`; untuk penjualan/pengeluaran/pakan, data dihapus dari tabelnya; untuk kesehatan, baris tanggal dihapus.
- Simpan selalu memanggil `sync_farm_data` sekali untuk settings + semua log, sehingga data tidak pernah tersimpan setengah-setengah. Jika syncs gagal, data tetap di cache lokal dan toast menampilkan error; polling otomatis tidak menimpa perubahan lokal yang belum terkirim.

## Model Berat & Fitur Ukuran Telur (Tersembunyi)

Semua produksi dan penjualan disimpan dalam kg. Satu peti dianggap 10 kg. Stok gudang adalah `stok awal + total panen − total terjual`, dalam kg. Fitur ukuran telur (kecil/sedang/besar/jumbo) tetap tersimpan di `dailyLogs[date].sizeMix` dan data lama `baseStock` untuk kompatibilitas, tetapi UI-nya disembunyikan. HDP memakai asumsi telur rata-rata 55 g; PDF juga menyebut asumsi ini. Data lama berbasis rak/butir diubah ke kg saat dibaca, dengan bobot per grade 50 g, 55 g, 65 g, dan 75 g.

## Setup Supabase

1. Buat proyek Supabase.
2. Jalankan `relational-migration.sql` (salin ke `supabase/migrations/202612111200_relational_farm.sql` juga) di SQL Editor, atau jalankan `supabase db push` untuk memakai migration tersebut. Migration membuat tabel relasional, RLS/grant, RPC `sync_farm_data`, dan memigrasikan isi `farm_state` lama sekali per akun. `farm_state` tidak dihapus agar bisa dicek/rollback.
3. Aktifkan Email provider di Authentication. Matikan **Allow anonymous sign-ins**. Nonaktifkan **Confirm email** agar pendaftaran langsung bisa masuk; bila dikaitkan dengan batas kirim email Supabase, ini menghindari pesan rate limit. Set Site URL ke `https://majujayafarm-egg.vercel.app`. Kalau nanti konfirmasi email diaktifkan lagi, tambahkan redirect URL produksi dan lokal.
4. Untuk Vercel, `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY` diatur sebagai environment Production; `npm run build` akan membuat `public/config.js` saat deploy. Untuk preview lokal, salin `public/config.js.example` menjadi `config.js` dan isi manually. `config.js` dikecualikan dari Git. Tanpa file ini, aplikasi tetap terbuka dan memakai cache lokal, tetapi data tidak tersinkron ke Supabase.
5. Buat akun lewat tombol **Buat akun**. Dengan konfirmasi email nonaktif, akun langsung bisa masuk; kalau konfirmasi diaktifkan, konfirmasi dulu sebelum masuk.

RLS membatasi setiap akun ke baris miliknya. Rust API hanya meneruskan JWT pengguna ke Supabase; ia tidak memakai `service_role` atau secret key.

## Verifikasi deployment

- Jalankan migration, lalu di SQL Editor cek: `select count(*) from public.production_logs;` etc. per tabel dan `select * from public.farm_migration_marks;`.
- Dengan sesi login, buat **Kelola Data > Panen**, input data, lalu **Edit** dan **Hapus**; pastikan stok/omzet berubah dan data tetap setelah refresh.
- Uji dua akun: akun kedua tidak melihat data akun pertama (RLS terpegang).
- Uji simpan ketika jaringan/matikan koneksi: toast error, data tetap di cache lokal, dan polling tidak menimpa sampai simpan ulang berhasil.
- Constraint tabel relasional menolak nilai tidak valid (kg <= 0, jumlah <= 0, dll.).

## Kalau muncul "anonymous sign-in are disabled"

Projek Supabase sengaja memakai email/password, bukan anonim. Pastikan **Authentication > Sign In / Providers**: Email aktif, **Allow new users to sign up** aktif, **Allow anonymous sign-ins** mati, dan **Confirm email** sesuai keinginan (saat ini nonaktif agar pendaftaran langsung masuk). Aplikasi tidak memanggil sign-in anonim; pesan itu biasanya berasal dari attempt lama atau konfigurasi provider yang berubah. Coba muat ulang halaman, isi email/kata sandi, lalu tekan **Buat akun** atau **Masuk**.

## Setup dan deploy Vercel

1. Pasang Rust stable dan Vercel CLI, lalu jalankan `vercel` dari folder ini.
2. Tambahkan environment variables di Vercel untuk Production, Preview, dan Development:
   - `SUPABASE_URL`
   - `SUPABASE_PUBLISHABLE_KEY`
3. Deploy ulang setelah mengisi variables dan `public/config.js`.
4. Uji `GET /api/farm` setelah login, simpan satu input, lalu pastikan data muncul kembali setelah refresh.

Rust Functions Vercel saat ini berstatus **Beta**. Jika runtime Rust tidak tersedia untuk akun/proyek, Netlify dapat meng-host frontend statis, tetapi API Rust perlu host/container terpisah; jangan mengubah API menjadi fungsi JavaScript tanpa persetujuan.

## Uji lokal

Dengan Rust, Node.js, dan Vercel CLI terpasang:

```sh
npm run check:rust
vercel dev
```

Buka URL lokal yang diberikan Vercel. Untuk tes database, isi `public/config.js` lokal dan siapkan environment variables lokal. Jangan commit file konfigurasi tersebut.

## Rust & build lokal

Rust 1.100.1 terpasang. Karena environment Windows ini tanpa linker MSVC, build memakai toolchain GNU + MinGW-w64:

```sh
rustup toolchain install stable-x86_64-pc-windows-gnu --profile minimal
x86_64-w64-mingw32-gcc --version
npm run check:rust
npm run build:rust
```

`api/farm.rs` sudah lolos `cargo check` dan `cargo build`. Kalau memakai MSVC, pasang Visual Studio Build Tools dengan workload C++ lalu `cargo check`.

## Preflight Supabase

```sh
npm run check:config
```

Script membaca `public/config.js` dan `.env`, menolak nilai placeholder, dan tidak mencetak key. Exit 0 hanya jika frontend dan API Supabase sudah terisi.

## Deploy Vercel

```sh
vercel login
vercel deploy --prod
```

Pada CLI 69, `--temporary` masih meminta login di mesin ini. Untuk Supabase:

```sh
supabase link --project-ref <PROJECT_REF>
supabase db push
```

Lalu isi `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY` di Vercel, serta `public/config.js` lokal.

`public/config.js` sengaja di gitignore. `vercel.json` memakai `npm run build`, sehingga deploy CLI/Git menulis config dari environment Vercel; tidak perlu file config yang di-commit.

## Batas starter ini

- Data farm disimpan per baris pada tabel relasional, tapi sinkronisasi masih menggantikan seluruh milik akun pada setiap simpan. Ini cocok untuk satu operator; dua perangkat yang menyimpan bersamaan dapat saling menimpa. `farm_state` lama hanya arsip dan tidak menjadi sumber data.
- Arus kas hanya akurat untuk penjualan dan biaya yang dicatat di aplikasi. Belum ada piutang, hutang, saldo bank, biaya telur rusak, rekonsiliasi kas, atau buku besar akuntansi.
- Tailwind masih memakai CDN dari file asal. Untuk produksi, pindahkan Tailwind ke build CLI agar CSS terkompilasi dan versi dependensi dikunci.
- Sebelum operasional nyata, lakukan uji migrasi/RLS, uji dua akun, backup database, dan review keamanan/deploy.
