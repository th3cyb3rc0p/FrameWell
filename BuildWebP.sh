#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export CLANG_MODULE_CACHE_PATH="$PWD"/ModuleCache
export MACOSX_DEPLOYMENT_TARGET=12.3
mkdir -p link/WebP.swiftmodule
cat > link/module.modulemap <<'MAP'
module libwebp {
  umbrella "../libwebp/include"
  export *
}
MAP
for CPU in arm64 x86_64; do
  export CPU
  mkdir -p "link/$CPU"
  find libwebp/libwebp/src libwebp/libwebp/sharpyuv -name '*.c' -print0 | xargs -0 -n 1 -P 6 bash -c 'xcrun clang -arch "$CPU" -O2 -Ilibwebp/libwebp -c "$0" -o "link/$CPU/${0//\//_}.o"'
  xcrun swiftc -target "$CPU-apple-macosx12.3" -swift-version 5 -O -whole-module-optimization -parse-as-library -module-name WebP -I link -emit-module -emit-module-path "link/WebP.swiftmodule/$CPU-apple-macos.swiftmodule" -emit-object -o "link/$CPU/WebP.o" $(find swiftwebp/Sources -name '*.swift')
  xcrun libtool -static -no_warning_for_no_symbols -o "link/$CPU.a" "link/$CPU/"*.o
done
xcrun lipo -create link/arm64.a link/x86_64.a -output link/libWebP.a
