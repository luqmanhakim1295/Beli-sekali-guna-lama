# SkrinShare

Share skrin iPhone ke phone lain melalui WiFi. Phone kedua hanya perlu browser.
Video dihantar terus antara dua phone, tanpa server luar.

## Pasang dari PC Windows

1. Di GitHub, buka **Actions** → build terkini yang hijau → muat turun **SkrinShare-ipa**, kemudian unzip.
2. Pasang [Sideloadly](https://sideloadly.io). Ikut arahan di situ tentang iTunes dan iCloud.
3. Sambung iPhone dengan kabel dan tekan **Trust**.
4. Tarik `SkrinShare.ipa` ke Sideloadly, masukkan Apple ID, tekan **Start**. Jangan pilih tetapan yang membuang app extension/PlugIns, sebab ia yang merakam skrin.
5. Di iPhone: Settings → General → VPN & Device Management → pilih Apple ID → **Trust**.
6. Settings → Privacy & Security → **Developer Mode** → hidupkan, kemudian restart.

Dengan Apple ID percuma, app perlu dipasang semula setiap 7 hari.

## Guna

1. Sambung kedua-dua phone ke WiFi yang sama.
2. Buka SkrinShare, tekan butang bulat, kemudian **Start Broadcast**.
3. Scan QR dengan phone kedua, atau buka alamat yang tertera dan masukkan PIN.

PIN bertukar setiap kali siaran bermula.

## Had

- Tiada audio, dan phone kedua tidak boleh mengawal iPhone.
- App DRM seperti Netflix keluar hitam.
- Siaran guna HTTP biasa tanpa penyulitan. Guna di WiFi yang dipercayai, bukan WiFi awam.
- Browser tidak dapat menghalang skrin phone kedua daripada tidur. Panjangkan Screen timeout jika perlu.

## Struktur

- `App/` – skrin utama: butang siaran, QR, PIN
- `Broadcast/` – extension ReplayKit yang menerima gambar skrin
- `Shared/` – pelayan HTTP, encoder JPEG dan halaman penonton (`viewer.html`)
- `project.yml` – projek Xcode, dijana dengan XcodeGen
