# Pemeriksaan UI integrasi Firebase

Lingkup: perubahan fungsional pada aplikasi yang sudah ada. Bahasa visual mengikuti DESIGN.md: hijau untuk status/aksi, font Inter, susunan metrik dan kontrol hidroponik. ENERGY 1 / RHYTHM 1 / MOTION 1. Fokus login adalah tombol Google; fokus monitoring adalah metrik sensor. Kartu memisahkan sensor dan tindakan perangkat. Tidak ada aset visual baru.

- PASS, konten: sumber live hanya Firebase; simulasi diberi label dan memakai service terpisah. Sensor invalid diuji tetap null.
- PASS, navigasi: empat tujuan tab tetap tersedia; tes widget menelusuri layar pada lebar 390 px dalam tema terang dan gelap tanpa exception layout.
- PASS, aksi: kontrol memakai callback pengiriman; mailbox sibuk/konflik diuji menolak overwrite dan retry. Kontrol live offline dinonaktifkan.
- PASS, state: login memiliki loading/error, riwayat memiliki loading/error/empty, telemetry tanpa data menunjukkan offline. Layar login Firebase terlihat di emulator API 33.
- PASS, kejujuran: tidak ada klaim login akun berhasil atau pengujian hardware berhasil. Keduanya tercatat belum diuji pada FIREBASE_SETUP.md.
- PASS, visual: memakai komponen, warna, font, light/dark, serta label aksi spesifik yang sudah ada; tanpa dekorasi, aset, testimoni, atau statistik pemasaran baru.

Pemeriksaan ini mencakup perubahan integrasi, bukan audit menyeluruh seluruh antarmuka lama. Pengujian end-to-end akun dan hardware tercatat terpisah sebagai pekerjaan yang belum dilakukan.
