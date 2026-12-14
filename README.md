# Pandawa 5
Website menu dan pemesanan makanan dengan GitHub Pages + Supabase.

## Fitur
Katalog dan kategori, pencarian, keranjang, checkout tamu, nama dan nomor pembeli, alamat serta Google Maps wajib untuk delivery, pickup gratis, ongkir yang dapat diatur admin termasuk gratis, WhatsApp, QRIS manual dengan upload bukti privat, pelacakan pesanan, dashboard admin, menu dan kategori, review dan balasan admin, serta request menu/saran.

## Setup
1. Buat project Supabase baru khusus Pandawa 5.
2. Jalankan seluruh schema.sql di SQL Editor.
3. Buat akun admin di Authentication > Users.
4. Ganti EMAIL_ADMIN_KAMU di query paling bawah schema.sql lalu jalankan query tersebut.
5. Ambil Project URL dan anon/public key dari Project Settings > API.
6. Ganti GANTI_DENGAN_SUPABASE_PROJECT_URL dan GANTI_DENGAN_SUPABASE_ANON_KEY di index.html.
7. Aktifkan GitHub Pages: Settings > Pages > Deploy from branch > main > /root.

Jangan masukkan service_role key ke kode website. Login admin dengan klik dua kali logo PANDAWA 5 di header.

QRIS baru tampil setelah URL gambar QRIS disimpan dan opsi diaktifkan admin. Pembayaran tetap diverifikasi manual. Ongkir versi awal berupa satu tarif tetap. Uji semua alur sebelum menerima pesanan sungguhan.
