# SkrinShare

Tengok skrin iPhone pada phone Android melalui WiFi. Percuma, tanpa akaun, iklan atau had masa.

## Android (disyorkan)

App dipasang di Android sahaja. iPhone guna Screen Mirroring yang memang ada.

1. Pasang APK SkrinShare di Android dan buka app.
2. Sambung kedua-dua phone ke WiFi yang sama, atau sambung iPhone ke hotspot Android.
3. Di iPhone: swipe turun dari bucu kanan atas → **Screen Mirroring** → **SkrinShare**.

App DRM seperti Netflix keluar hitam. Hidupkan PIN dalam Tetapan jika guna WiFi yang dikongsi.

### Bina APK

Perlu JDK 21, Android SDK 37, NDK 27.0.12077973, CMake, `make` dan `perl`.

```
cd android && ./gradlew assembleDebug
```

Untuk APK release, tambah `storeFile`, `storePassword` dan `keyAlias` dalam `android/local.properties`.
Kunci tandatangan tidak disimpan dalam repo.

### Kredit dan lesen

Folder `android/` ialah versi ubah suai (Disember 2026) bagi
[AirPlay Server 0.0.36](https://f-droid.org/packages/io.github.jqssun.airplay/) oleh jqssun, yang berasaskan
[UxPlay](https://github.com/FDH2/UxPlay). Lesennya GPL-3.0, lihat `android/LICENSE`. Perubahan: nama, ikon,
warna, terjemahan BM, panduan pada skrin utama, dan app tidak lagi bermula sendiri bila phone dihidupkan.
Kod pihak ketiga ada dalam `android/third_party.tar.xz`, dengan patch UxPlay sudah ditampal.

## iPhone (alternatif)

App iPhone yang menghantar skrin ke browser. Pemasangannya perlu PC, dan perlu diulang setiap 7 hari
dengan Apple ID percuma.

### Pasang dari PC Windows

1. Di GitHub, buka **Actions** → build terkini yang hijau → muat turun **SkrinShare-ipa**, kemudian unzip.
2. Pasang [Sideloadly](https://sideloadly.io). Ikut arahan di situ tentang iTunes dan iCloud.
3. Sambung iPhone dengan kabel dan tekan **Trust**.
4. Tarik `SkrinShare.ipa` ke Sideloadly, masukkan Apple ID, tekan **Start**. Jangan pilih tetapan yang membuang app extension/PlugIns, sebab ia yang merakam skrin.
5. Di iPhone: Settings → General → VPN & Device Management → pilih Apple ID → **Trust**.
6. Settings → Privacy & Security → **Developer Mode** → hidupkan, kemudian restart.

Dengan Apple ID percuma, app perlu dipasang semula setiap 7 hari.

### Guna

1. Sambung kedua-dua phone ke WiFi yang sama.
2. Buka SkrinShare, tekan butang bulat, kemudian **Start Broadcast**.
3. Scan QR dengan phone kedua, atau buka alamat yang tertera dan masukkan PIN.

PIN bertukar setiap kali siaran bermula.

### Had

- Tiada audio, dan phone kedua tidak boleh mengawal iPhone.
- App DRM seperti Netflix keluar hitam.
- Siaran guna HTTP biasa tanpa penyulitan. Guna di WiFi yang dipercayai, bukan WiFi awam.
- Browser tidak dapat menghalang skrin phone kedua daripada tidur. Panjangkan Screen timeout jika perlu.

### Struktur

- `App/` – skrin utama: butang siaran, QR, PIN
- `Broadcast/` – extension ReplayKit yang menerima gambar skrin
- `Shared/` – pelayan HTTP, encoder JPEG dan halaman penonton (`viewer.html`)
- `project.yml` – projek Xcode, dijana dengan XcodeGen
