#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export CLANG_MODULE_CACHE_PATH="$PWD/ModuleCache"
mkdir -p "$CLANG_MODULE_CACHE_PATH"
/bin/bash BuildWebP.sh
build=(xcodebuild -project Source/macshot.xcodeproj -derivedDataPath "$PWD/build" -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO)
if [[ ${1:-} == test ]]; then
  "${build[@]}" -scheme macshotTests -configuration Debug build-for-testing
  xcrun xctest -XCTest macshotTests.FramewellTests,macshotTests.HistoryTransactionTests,macshotTests.ScreenshotHistoryTests,macshotTests.AnnotationPersistenceTests,macshotTests.AnnotationGeometryTests,macshotTests.ScrollFrameAnalyzerTests,macshotTests.BuildVariantTests,macshotTests.LocalizationTests "$PWD/build/Build/Products/Debug/macshotTests.xctest"
  exit $?
fi
"${build[@]}" -scheme macshot -configuration Release build
app="$PWD/build/Build/Products/Release/Framewell.app"
codesign --force --sign - --entitlements Source/macshot/macshot.entitlements --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"
printf '\nBuilt %s\n' "$app"
