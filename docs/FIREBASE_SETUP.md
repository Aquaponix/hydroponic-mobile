# Integrasi Firebase Android

Project: `hidroponik-iot-2026` (Spark). Aplikasi Android: `com.aquaponix.hidroponik`.
Realtime Database: https://hidroponik-iot-2026-default-rtdb.asia-southeast1.firebasedatabase.app
Lokasi: Singapore (`asia-southeast1`).

## Sudah dipasang

- `firebase_core`, `firebase_auth`, `firebase_database`, `firebase_messaging`, `flutter_local_notifications`, `google_sign_in`, `http`, dan `shared_preferences`.
- `lib/firebase_options.dart`, `android/app/google-services.json`, plugin Google Services, izin Internet & `POST_NOTIFICATIONS`, channel FCM `hidroponik_alerts_channel`, ikon status bar `ic_stat_hidroponik`, minimum Android API 24.
- Login Google dan pemeriksaan `/allowed_users/<uid>` dari server. Akun awal: `nandabagassaputra06@gmail.com`. Izin operator memakai UID akun Firebase dengan login Google dan email terverifikasi.
- SHA-1 dan SHA-256 debug terdaftar. Sertifikat release harus ditambahkan jika memakai signing key lain.
- Telemetry langsung, status offline setelah 30 detik, data sensor invalid tetap kosong, dan relay dari snapshot firmware.
- Riwayat 24 jam / 7 hari / 30 hari, paginasi 500 catatan, urutan timestamp, deduplikasi event, gap sensor invalid, dan salin CSV.
- Perintah melalui transaksi REST ETag (GET lalu conditional PUT), tanpa antrean offline SDK atau retry otomatis. Mailbox terisi atau konflik ETag membatalkan pengiriman. Hasil menunggu telemetry dengan boot ID sama, sequence naik, dan command cocok. Timeout bukan bukti pompa belum berjalan; periksa alat sebelum mengulang.
- Kalibrasi hanya dibuka setelah `SETPOMPA:0` dikonfirmasi. Pengaktifan sirkulasi memerlukan tindakan pengguna setelah probe dan selang dikembalikan. Test 10 detik memakai `TEST10`, simpan volume memakai `CALPUMP`.
- Mode simulasi tetap tersedia secara eksplisit dan tidak menulis ke perangkat.

## Aturan database

`firebase/database.rules.json` telah dideploy. Sumbernya adalah kontrak firmware di workspace Hidroponik. Ekspresi flag sensor dikoreksi menjadi perbandingan boolean eksplisit agar lolos compiler Firebase. Akses publik ditutup; permintaan tanpa login ke telemetry menghasilkan HTTP 401.

Operator terdaftar membaca telemetry/riwayat dan menulis command. Akun ESP32 hanya menulis telemetry, append history, dan mengosongkan command. Whitelist hanya diubah administrator. Tidak ada aturan test mode publik.

## Mencoba di HP

1. Pasang `build/app/outputs/flutter-apk/app-debug.apk` atau jalankan `flutter run`.
2. Pilih Masuk dengan Google dan akun awal di atas. Pengujian login akun pada HP ditunda sesuai pilihan pemilik.
3. Tanpa ESP32 terhubung, dashboard menampilkan Offline dan tombol perangkat dinonaktifkan. Ini tidak menunjukkan kegagalan konfigurasi Flutter.

## ESP32, tahap berikutnya

Firmware `HidroponikESP32/config.h` saat integrasi masih memiliki konfigurasi Firebase dan akun perangkat kosong. Firmware tidak diubah atau diflash pada pekerjaan integrasi Flutter ini.

Sebelum pengujian alat nyata: aktifkan provider Email/Password untuk perangkat, buat akun ESP32 di Firebase Authentication, lalu daftarkan UID-nya di `/allowed_devices/<uid> = true` melalui administrator. Isi API key project, host database, email/password perangkat, serta Wi-Fi pada konfigurasi firmware secara lokal. Jangan menempelkan password ke chat atau menyimpan kredensial perangkat pada Flutter.

Saat firmware terhubung, pastikan telemetry memakai schema 1 dan timestamp NTP milidetik. Sirkulasi harus tetap OFF saat boot. Uji relay dan kalibrasi secara fisik mengikuti kontrak firmware. Aplikasi tidak menyediakan akun perangkat atau data telemetry palsu untuk melewati pengujian ini.

## Verifikasi

- `flutter analyze`: tanpa temuan.
- `flutter test`: 18 tes lolos, termasuk parser sensor kosong, freshness, acknowledgement, mailbox sibuk/konflik, token di error, serta UI demo light/dark.
- `flutter build apk --debug`: berhasil.
- Emulator Android API 33 membuka layar login dengan Firebase aktif.
- Deploy rules berhasil, akses tanpa login ditolak HTTP 401.
- Login akun Google pada HP dan pengujian pompa/sensor fisik belum dilakukan.

Referensi: [setup Flutter](https://firebase.google.com/docs/flutter/setup), [Google Sign-In](https://firebase.google.com/docs/auth/flutter/federated-auth), [conditional REST requests](https://firebase.google.com/docs/database/rest/save-data#section-conditional-requests).

## Menambah atau mencabut pengguna berdasarkan UID

1. Anggota login Google di aplikasi sekali agar akun muncul di Firebase Authentication. Akun belum terdaftar tetap kembali ke login dengan pesan penolakan.
2. Firebase Console → Authentication → Users → cari email anggota → salin User UID.
3. Realtime Database → Data → `allowed_users` → tambah child dengan key UID dan value boolean `true`, bukan string.
4. Anggota mencoba login kembali. Ubah value menjadi `false` untuk mencabut izin.

```json
{"allowed_users": {"UID_DARI_AUTHENTICATION": true}}
```

Rules hanya memakai UID, tidak ada fallback ke `allowed_emails`. Data whitelist email lama disimpan sebagai cadangan dan tidak memberi izin akses. Whitelist ESP32 tetap `/allowed_devices/<uid>`. Daftar hanya dapat diubah administrator; pengguna hanya boleh membaca entri UID sendiri.

Tes rules lokal: jalankan `firebase emulators:exec --only database --project demo-hidroponik-whitelist --config firebase.rules-test.json "node test/uid_whitelist_rules_test.cjs"`. Tes hanya memakai emulator localhost dan project demo. UID terdaftar diterima; UID lain dengan email yang sama, email belum diverifikasi, provider password, value false/string, izin email saja, dan akses anonim ditolak.

Penolakan akses: pengguna kembali ke halaman login dengan pesan email belum diizinkan di bawah tombol Google. Sesi akun yang ditolak ditutup; pesan lama dibersihkan saat mencoba login berikutnya. Tes widget memeriksa pesan pada tema terang/gelap di lebar 390 px dan tombol coba login kembali.

## Firebase Cloud Messaging (FCM)

- **Channel Android**: `hidroponik_alerts_channel` (`Importance.high`), ikon status bar `@drawable/ic_stat_hidroponik`.
- **Topik broadcast**: operator yang login dengan notifikasi aktif otomatis berlangganan topik `hidroponik_alerts`. Saat logout, izin dicabut, atau tombol **Notifikasi Sensor** di Profil dimatikan, perangkat otomatis berhenti berlangganan dan menghapus tokennya dari RTDB.
- **Penyimpanan token RTDB**: `/fcm_tokens/<uid>/t_<hash>` menyimpan `{ token, platform, updated_at }` hanya untuk UID operator terverifikasi yang terdaftar di `allowed_users`. Deploy ulang rules setelah perubahan dengan `firebase deploy --only database`.
- **Navigasi saat notifikasi ditekan**: sertakan custom data `screen` (opsional) bernilai `dashboard`, `control`, `calibration`, atau `history` untuk membuka tab terkait secara otomatis.
- **Cara tes cepat (paket Spark gratis)**:
  1. Buka aplikasi, login Google, buka **Profil & Pengaturan** → pastikan **Notifikasi Sensor** aktif → tekan **Salin** pada baris **Token FCM**.
  2. Di Firebase Console → **Messaging** → **Create your first campaign** → **Firebase Notification messages** → isi judul & isi pesan → klik **Send test message** → tempel Token FCM → **Test** (atau kirim kampanye ke **Topic** `hidroponik_alerts`).
  3. Untuk notifikasi otomatis saat ESP32 mencatat event di `/hidroponik/history`, gunakan Firebase Cloud Functions (memerlukan paket Blaze) atau worker eksternal dengan Firebase Admin SDK; **firmware ESP32 tidak perlu diubah** untuk mengirim FCM langsung.

## Signing Tim (Debug Bersama & Release Keystore)

`android/app/build.gradle.kts` mendukung dua konfigurasi signing opsional yang seluruh file kuncinya otomatis di-ignore oleh `android/.gitignore`:

1. **Debug bersama satu tim (`android/app/team-debug.keystore`)**:
   - Letakkan file `team-debug.keystore` yang dibagikan secara privat oleh ketua proyek ke `android/app/team-debug.keystore`.
   - Saat file ini ada, `flutter run` dan `flutter build apk --debug` di laptop seluruh anggota tim otomatis memakai SHA-1/SHA-256 yang sama dengan yang sudah terdaftar di Firebase Console (tanpa perlu mendaftarkan SHA tiap laptop satu per satu).
   - Jika file ini tidak ada, Gradle tetap otomatis memakai `~/.android/debug.keystore` bawaan laptop.
2. **Release keystore terpisah (`android/key.properties` + `android/app/upload-keystore.jks`)**:
   - Salin `android/key.properties.example` menjadi `android/key.properties`, isi password/alias sesuai keystore release, dan daftarkan SHA-1/SHA-256 keystore release 1× di Firebase Console lalu unduh ulang `android/app/google-services.json`.
   - Jika `android/key.properties` belum dibuat, `flutter build apk --release` otomatis memakai konfigurasi `debug` (termasuk `team-debug.keystore` bila tersedia) sehingga APK tetap bisa langsung dipakai login Google di semua HP anggota tim.
   - **Jangan pernah commit** `team-debug.keystore`, `upload-keystore.jks`, atau `android/key.properties` ke GitHub.
