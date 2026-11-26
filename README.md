<div align="center">

# Hidroponik Pintar | Mobile

Monitoring sensor dan kendali sistem hidroponik berbasis ESP32.

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.13.3-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-API%2024%2B-3DDC84?logo=android&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Authentication%20%2B%20RTDB-DD2C00?logo=firebase&logoColor=white)

[Mobile](https://github.com/Aquaponix/hydroponic-mobile) · [Web](https://github.com/Aquaponix/hydroponic-web) · [Branch](https://github.com/Aquaponix/hydroponic-mobile/branches)

</div>

---

## Sekilas

Aplikasi Android berbasis Flutter untuk memantau sistem hidroponik, mengatur target nutrisi, serta melakukan kalibrasi sensor dan pompa. Data perangkat dibaca melalui Firebase Realtime Database. Mode simulasi tersedia untuk mencoba alur aplikasi tanpa mengirim perintah ke ESP32.

## Cakupan branch

**Branch: `feature/shared-foundation`**

Fondasi bersama: konfigurasi, model data, layanan, state, dan komponen antarmuka.

Branch ini berisi fondasi dan modul yang tercantum sebagai **Tersedia** di bawah. Entry point aplikasi lengkap belum ada. Gunakan `main` untuk menjalankan seluruh aplikasi; langkah instalasi di README ini beralih ke `main` terlebih dahulu.

## Fitur

| Modul | Kemampuan | Pada branch ini |
| --- | --- | --- |
| Login | Login Google dengan izin berdasarkan UID Firebase; pilihan Jelajahi Simulasi. | [Tersedia di main](https://github.com/Aquaponix/hydroponic-mobile/tree/main) |
| Dashboard | Pembacaan pH, TDS, suhu, kelembapan, status relay, dan kondisi perangkat. | [Tersedia di main](https://github.com/Aquaponix/hydroponic-mobile/tree/main) |
| Kontrol | Pengaturan target pH/TDS, sirkulasi, dan pengujian pompa dengan status perintah. | [Tersedia di main](https://github.com/Aquaponix/hydroponic-mobile/tree/main) |
| Kalibrasi | Kalibrasi sensor pH/TDS dan volume pompa melalui alur pengujian. | [Tersedia di main](https://github.com/Aquaponix/hydroponic-mobile/tree/main) |
| Riwayat | Grafik dan log 24 jam, 7 hari, atau 30 hari; salin CSV. | [Tersedia di main](https://github.com/Aquaponix/hydroponic-mobile/tree/main) |
| Profil | Informasi sesi, status koneksi, pilihan tema, dan keluar dari akun atau simulasi. | [Tersedia di main](https://github.com/Aquaponix/hydroponic-mobile/tree/main) |

## Arsitektur

Alur aplikasi lengkap pada `main`:

```mermaid
flowchart LR
  UI[Halaman Flutter] --> Controller[AppController]
  Controller --> Live[FirebaseTelemetryService]
  Controller --> Demo[MockTelemetryService]
  Live --> Auth[Firebase Authentication]
  Live <--> DB[Realtime Database]
  DB <--> Device[ESP32]
  Demo --> Local[Data simulasi lokal]
```

## Teknologi

| Bagian | Teknologi |
| --- | --- |
| Antarmuka | Flutter, Material, font Inter |
| Bahasa | Dart, SDK `^3.13.3` |
| Platform | Android; minimum API 24 |
| Data dan akses | Firebase Core, Authentication, Realtime Database, Google Sign-In |
| Pengujian | Flutter Test dan Firebase Database Emulator |

## Struktur repository

Path berikut tersedia pada branch `feature/shared-foundation`:

| Path | Tanggung jawab |
| --- | --- |
| `lib/controllers/` | State aplikasi dan koordinasi tindakan |
| `lib/models/` | Model dan validasi telemetry |
| `lib/services/` | Firebase, simulasi, dan command mailbox |
| `lib/theme/` | Warna dan tema antarmuka |
| `lib/widgets/` | Komponen dan grafik bersama |
| `android/` | Konfigurasi platform Android |
| `assets/` | Logo dan font |
| `firebase/` | Security Rules Realtime Database |
| `docs/` | Panduan konfigurasi dan pemeriksaan |
| `test/` | Tes logika, widget, dan aturan akses |

## Prasyarat

- Flutter SDK yang menyertakan Dart sesuai batas `^3.13.3` pada `pubspec.yaml`.
- Android SDK, Android Studio atau perangkat Android dengan USB debugging.
- Emulator atau perangkat dengan Android API 24 ke atas.
- JDK 17 untuk konfigurasi Android project.
- Akses project Firebase untuk mode perangkat nyata.

## Instalasi

```powershell
git clone https://github.com/Aquaponix/hydroponic-mobile.git
cd hydroponic-mobile
git switch main
flutter doctor
flutter pub get
```

## Konfigurasi

### Simulasi

Jalankan aplikasi dan pilih **Jelajahi Simulasi** pada layar login. Sesi demo memakai layanan lokal dan tidak mengirim perintah ke perangkat. Entry point tetap menginisialisasi Firebase Android saat aplikasi dibuka.

### Firebase Android

Konfigurasi project berada di `lib/firebase_options.dart` dan `android/app/google-services.json`. Integrasi Firebase saat ini hanya dikonfigurasi untuk Android.

1. Cocokkan kedua file dengan project Firebase yang digunakan.
2. Aktifkan provider Google pada Firebase Authentication.
3. Daftarkan aplikasi Android dengan application ID `com.example.iot_hidroponik_app` dan sertifikat SHA-1/SHA-256 sesuai signing key.
4. Pastikan akun Google memiliki email terverifikasi, lalu daftarkan UID-nya sebagai boolean `true` di `/allowed_users/<uid>` melalui administrator.
5. Gunakan aturan akses pada `firebase/database.rules.json`. Akun perangkat dikelola terpisah melalui `/allowed_devices/<uid>`.

Panduan lengkap: [Integrasi Firebase Android](docs/FIREBASE_SETUP.md).

| Path database | Kegunaan |
| --- | --- |
| `hidroponik/telemetry` | Pembacaan sensor, relay, dan status firmware |
| `hidroponik/command` | Mailbox perintah perangkat |
| `hidroponik/history` | Riwayat telemetry dan aktivitas |
| `allowed_users/<uid>` | Izin operator berdasarkan UID |
| `allowed_devices/<uid>` | Izin akun ESP32 |

## Menjalankan

Dari branch lengkap yang dipilih pada langkah instalasi:

```powershell
flutter devices
flutter run
```

Membuat APK debug:

```powershell
flutter build apk --debug
```

Hasil: `build/app/outputs/flutter-apk/app-debug.apk`.

## Pengujian

Pemeriksaan aplikasi lengkap dijalankan dari `main`, `develop`, atau `feature/navigasi`:

```powershell
flutter analyze
flutter test
```

Tes mencakup kontrak telemetry, command mailbox, akses UID, dan interaksi widget. Tes aturan akses tambahan membutuhkan Node.js, Java, serta Firebase CLI dan hanya menggunakan emulator lokal:

```powershell
firebase emulators:exec --only database --project demo-hidroponik-whitelist --config firebase.rules-test.json "node test/uid_whitelist_rules_test.cjs"
```

## Catatan operasional

- Data sensor yang tidak valid tidak diubah menjadi pembacaan nol. Telemetry yang berumur lebih dari 30 detik dianggap tidak segar.
- Pengiriman perintah menunggu konfirmasi ESP32; timeout berarti hasil tindakan belum diketahui dan perlu diperiksa pada perangkat.
- Konfigurasi build release saat ini masih memakai signing key debug. Siapkan signing release sebelum distribusi produksi.
- Firmware ESP32 dikelola di luar repository ini. Pengujian pompa dan sensor fisik tetap dilakukan pada perangkat.
- Lisensi font Inter tersedia di [assets/fonts/OFL.txt](assets/fonts/OFL.txt).

## Alur pengembangan

```text
feature/<nama-fitur>  ->  develop  ->  main
```

| Branch | Peran |
| --- | --- |
| [`feature/shared-foundation`](https://github.com/Aquaponix/hydroponic-mobile/tree/feature/shared-foundation) | Fondasi bersama dan layanan data |
| [`feature/login`](https://github.com/Aquaponix/hydroponic-mobile/tree/feature/login) | Autentikasi dan pilihan simulasi |
| [`feature/dashboard`](https://github.com/Aquaponix/hydroponic-mobile/tree/feature/dashboard) | Ringkasan monitoring |
| [`feature/kontrol`](https://github.com/Aquaponix/hydroponic-mobile/tree/feature/kontrol) | Target dan tindakan perangkat |
| [`feature/kalibrasi`](https://github.com/Aquaponix/hydroponic-mobile/tree/feature/kalibrasi) | Kalibrasi sensor dan pompa |
| [`feature/riwayat`](https://github.com/Aquaponix/hydroponic-mobile/tree/feature/riwayat) | Grafik, log, dan CSV |
| [`feature/profil`](https://github.com/Aquaponix/hydroponic-mobile/tree/feature/profil) | Akun, pengaturan, dan informasi sistem |
| [`feature/navigasi`](https://github.com/Aquaponix/hydroponic-mobile/tree/feature/navigasi) | Entry point dan penghubung halaman |
| [`develop`](https://github.com/Aquaponix/hydroponic-mobile/tree/develop) | Integrasi antarfitur |
| [`main`](https://github.com/Aquaponix/hydroponic-mobile/tree/main) | Hasil akhir integrasi |

Buat perubahan pada branch fitur sesuai modul, periksa hasil integrasi di `develop`, lalu gabungkan ke `main`. Gunakan pesan commit singkat, misalnya `feat: tambah filter riwayat`, `fix: perbaiki status koneksi`, atau `docs: perbarui README`.
