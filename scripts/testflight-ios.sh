#!/usr/bin/env bash
# Archiva la app iOS y, con --upload, la sube a TestFlight (solo pruebas internas).
# Requiere tener la cuenta de Apple iniciada en Xcode > Settings > Accounts.
set -euo pipefail
cd "$(dirname "$0")/../ios"

BUILD_NUMBER="$(date +%Y%m%d%H%M)"   # Siempre creciente, como exige App Store Connect.
ARCHIVE="build/SANTiaGO-$BUILD_NUMBER.xcarchive"

xcodebuild -project SANTiaGO.xcodeproj -scheme SANTiaGO -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" -allowProvisioningUpdates -quiet archive
echo "Archivo creado: ios/$ARCHIVE"

if [[ "${1:-}" == "--upload" ]]; then
  xcodebuild -exportArchive -archivePath "$ARCHIVE" \
    -exportOptionsPlist ExportOptions-TestFlight.plist \
    -exportPath "build/export-$BUILD_NUMBER" -allowProvisioningUpdates
fi
