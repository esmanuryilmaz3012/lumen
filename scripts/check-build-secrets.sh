#!/usr/bin/env bash
# §16: "Gemini veya başka bir API anahtarı hiçbir istemci build'inde bulunmaz."
#
# Derlenmiş istemci çıktılarını (APK'lar ve web derlemesi) API anahtarı ve
# özel anahtar kalıplarına karşı tarar. Kaynak kod taraması CI'daki
# "secrets-guard" işinde; bu betik derleyicinin veya bir ortam değişkeninin
# çıktıya bir şey gömmediğini denetler.
#
# Kullanım: scripts/check-build-secrets.sh <apk|klasör>...
# Hiç argüman verilmezse bilinen çıktı yollarına bakar. Bulursa 1 ile çıkar.
set -euo pipefail

cd "$(dirname "$0")/.."

PATTERN='AIza[0-9A-Za-z_-]{35}|sk-ant-[0-9A-Za-z_-]{20,}|sk-(proj-)?[0-9A-Za-z]{32,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|GEMINI_API_KEY=[^[:space:]"]+|GOOGLE_API_KEY=[^[:space:]"]+'

targets=("$@")
if [ ${#targets[@]} -eq 0 ]; then
  while IFS= read -r f; do targets+=("$f"); done < <(
    ls apps/mobile/build/app/outputs/flutter-apk/*.apk \
       apps/sms_gateway/build/app/outputs/flutter-apk/*.apk 2>/dev/null || true)
  [ -d apps/web/build/web ] && targets+=(apps/web/build/web)
fi
if [ ${#targets[@]} -eq 0 ]; then
  echo "Taranacak derleme çıktısı yok (önce APK veya web derlemesi alın)." >&2
  exit 2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
found=0
for t in "${targets[@]}"; do
  dir=$t
  if [ -f "$t" ]; then
    dir="$work/$(basename "$t").d"
    mkdir -p "$dir"
    unzip -qq -o "$t" -d "$dir"
  fi
  if LC_ALL=C grep -rEaol "$PATTERN" "$dir" >"$work/hits" 2>/dev/null; then
    echo "ANAHTAR BULUNDU: $t" >&2
    sed "s#^$work/##" "$work/hits" >&2
    found=1
  else
    echo "temiz: $t"
  fi
done
exit $found
