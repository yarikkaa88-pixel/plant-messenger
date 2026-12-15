#!/usr/bin/env bash
# Сборка НЕПОДПИСАННОГО IPA для PLANT (нужен macOS + Xcode).
#
# Запуск из корня проекта (там, где pubspec.yaml):
#   chmod +x make_unsigned_ipa.sh
#   ./make_unsigned_ipa.sh
#
# Результат: build/ios/ipa/Runner-unsigned.ipa
#
# Неподписанный IPA нельзя установить на обычный iPhone напрямую —
# его нужно до-подписать (AltStore / Sideloadly / TrollStore / свой сертификат).
set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Ошибка: неподписанный IPA собирается только на macOS (нужен Xcode)." >&2
  echo "На Windows используйте GitHub Actions: .github/workflows/build_unsigned_ipa.yml" >&2
  exit 1
fi

APP_PATH="build/ios/iphoneos/Runner.app"
OUT_DIR="build/ios/ipa"
OUT_IPA="$OUT_DIR/Runner-unsigned.ipa"

echo "[1/3] flutter pub get"
flutter pub get

echo "[2/3] flutter build ios --release --no-codesign"
flutter build ios --release --no-codesign

if [[ ! -d "$APP_PATH" ]]; then
  echo "Ошибка: не найдено приложение $APP_PATH" >&2
  exit 1
fi

echo "[3/3] Упаковка Payload → $OUT_IPA"
rm -rf Payload "$OUT_IPA"
mkdir -p Payload "$OUT_DIR"
cp -R "$APP_PATH" Payload/
zip -qry "$OUT_IPA" Payload
rm -rf Payload

ls -lh "$OUT_IPA"
echo "Готово: $OUT_IPA"
