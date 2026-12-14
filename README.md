# Pandawa 5

Website katalog dan pemesanan makanan untuk usaha keluarga. Frontend memakai GitHub Pages dan backend memakai Supabase.

## Isi repository
- `index.html`: storefront, checkout, pelacakan pesanan, review, form request, dan dashboard admin.
- `schema.sql`: skema database awal. Jalankan **sekali saja** pada project Supabase Pandawa 5 yang masih baru.
- `admin-repair.sql`: perbaikan hak akses tabel/API, pendaftaran admin, dan fungsi checkout. File ini boleh dijalankan ulang.

## Setup awal
1. Gunakan project Supabase khusus Pandawa 5, bukan project untuk aplikasi lain.
2. Buka Supabase SQL Editor, lalu jalankan seluruh isi `schema.sql` satu kali.
3. Buat akun melalui Authentication → Users.
4. Buka `admin-repair.sql` dan jalankan seluruh isinya setelah `schema.sql`. File ini memberi hak akses API yang dibutuhkan untuk katalog, pengaturan, review, request, dan dashboard admin, sekaligus mendaftarkan akun admin `masterf3526@gmail.com`. File ini aman dijalankan ulang.
5. Pastikan URL project dan Publishable key di bagian atas `index.html` sesuai dengan project Pandawa 5. Gunakan hanya Publishable/anon key di frontend; jangan pernah menaruh service_role key di website.
6. Aktifkan GitHub Pages: Settings → Pages → Deploy from a branch → `main` → `/ (root)`.

## Login admin
Klik tombol **Login** di header. Dashboard hanya ditampilkan setelah autentikasi berhasil dan akun terdaftar pada tabel `public.admins`. Jika login gagal, pesan penyebab akan tampil pada form.

## Fitur
Katalog dan kategori, pencarian, keranjang, checkout tanpa akun pelanggan, alamat dan tautan Google Maps untuk pengantaran, pickup gratis, ongkir yang dapat diatur admin, konfirmasi WhatsApp, pembayaran QRIS manual dengan bukti privat, pelacakan pesanan, dashboard admin, pengelolaan menu/kategori, review dan balasan admin, serta request menu/saran.

## Catatan keamanan dan operasional
- Jangan pernah memasukkan service_role key ke `index.html`.
- QRIS baru tersedia setelah gambar disimpan dan QRIS diaktifkan admin. Pembayaran harus diverifikasi manual.
- Ongkir versi awal memakai satu tarif tetap.
- Jangan menjalankan ulang `schema.sql` pada database yang sudah berisi tabel dan policy; gunakan `admin-repair.sql` untuk patch hak akses yang aman dijalankan ulang.
- Uji alur pesanan, pembayaran, dan akses admin sebelum menerima pesanan sungguhan.
