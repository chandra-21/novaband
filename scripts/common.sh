# Dipakai skrip lain. Mengompilasi untuk Mac tanpa Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."
CLT=/Library/Developer/CommandLineTools
B="$PWD/build"; mkdir -p "$B"
FLAGS=(-swift-version 5 -target arm64-apple-macosx14.0 -module-cache-path "$B/cache")
if ! xcodebuild -license check >/dev/null 2>&1; then
  export DEVELOPER_DIR="$CLT" # juga saat Xcode ada tetapi lisensinya belum disetujui
  FLAGS+=(-sdk "$CLT/SDKs/MacOSX15.5.sdk")
  # Command Line Tools ini punya dua modulemap yang bentrok; yang lama disembunyikan saat kompilasi saja.
  if [ -f "$CLT/usr/include/swift/module.modulemap" ] && [ -f "$CLT/usr/include/swift/bridging.modulemap" ]; then
    : > "$B/empty.modulemap"
    echo "{\"version\":0,\"case-sensitive\":\"false\",\"roots\":[{\"name\":\"$CLT/usr/include/swift\",\"type\":\"directory\",\"contents\":[{\"name\":\"module.modulemap\",\"type\":\"file\",\"external-contents\":\"$B/empty.modulemap\"}]}]}" > "$B/overlay.yaml"
    FLAGS+=(-vfsoverlay "$B/overlay.yaml" -Xcc -ivfsoverlay -Xcc "$B/overlay.yaml")
  fi
fi
