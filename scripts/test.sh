#!/bin/bash
# Menguji logika navigasi, lalu menjalankan rute sungguhan dengan GPS buatan (butuh internet) dan menyimpan gambar layar band.
source "$(dirname "$0")/common.sh"
swiftc "${FLAGS[@]}" -parse-as-library $(ls Novaband/*/*.swift Novaband/Bridge/BlueBand/*.swift | grep -v NovabandApp.swift) Tests/Checks.swift -o "$B/checks"
"$B/checks" "$B" -AppleLanguages '(id)'
