# Novaband

Aplikasi iPhone untuk Xiaomi Smart Band 10: navigasi dengan peta mini di band, jembatan data kesehatan ke Apple Health, dan wajah jam buatan sendiri.

> Status: belum diuji pada band asli.

## Isi

| Folder | Isi |
|---|---|
| `Novaband/` | Aplikasi iPhone (SwiftUI, iOS 17+) |
| `band/` | Aplikasi peta mini untuk band (Xiaomi Vela quick app) |
| `tools/` | Pembuat logo |

## Membuat aplikasi iPhone

Buka `Novaband.xcodeproj` di Xcode, pilih tim Anda di Signing & Capabilities, lalu jalankan ke iPhone.

## Membuat aplikasi band

Berkas jadinya sudah ada di `Novaband/Resources/bandnav.rpk`. Untuk membuatnya sendiri, siapkan kunci tanda tangan sekali saja. Simpan kuncinya baik-baik, karena pembaruan harus memakai kunci yang sama.

```sh
cd band
npm install
mkdir -p sign/debug
openssl req -newkey rsa:2048 -nodes -keyout sign/debug/private.pem -x509 -days 7300 -subj "/CN=Novaband" -out sign/debug/certificate.pem
npm run build
```

Salin hasilnya dari `band/dist/` ke `Novaband/Resources/bandnav.rpk`.

## Kode pihak ketiga

Lihat [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Proyek ini tidak berafiliasi dengan Xiaomi atau Apple.
