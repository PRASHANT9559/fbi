#!/usr/bin/env bash
# Build the native intelligence engine and stage libdb_core.so for Flutter.
#
# The Rust crate is a cdylib; Flutter cannot call the original JNI symbols, so
# this script builds the crate (which now also exports the C ABI in
# rust-core/src/ffi.rs) and copies the result to the Android jniLibs folders.
#
# Usage:
#   scripts/build_native.sh            # host build -> rust-core/target/release
#   scripts/build_native.sh android    # also stage jniLibs for the current ABI
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CRATE="$ROOT/rust-core"
OUT="$CRATE/target/release"

cd "$CRATE"
cargo build --release

if [[ "${1:-}" == "android" ]]; then
  case "$(uname -m)" in
    aarch64|arm64) ABI=arm64-v8a ;;
    armv7l|arm)    ABI=armeabi-v7a ;;
    x86_64)        ABI=x86_64 ;;
    i686)          ABI=x86 ;;
    *) echo "Unknown host architecture: $(uname -m)" >&2; exit 1 ;;
  esac

  DEST="$ROOT/android/app/src/main/jniLibs/$ABI"
  mkdir -p "$DEST"
  cp "$OUT/libdb_core.so" "$DEST/libdb_core.so"
  echo "Staged $DEST/libdb_core.so (ABI $ABI)"

  cat <<EOF

Next: place libdb_core.so in jniLibs for every ABI you ship, e.g.
  arm64-v8a, armeabi-v7a, x86_64
then run:
  flutter pub get && flutter run --release
EOF
else
  echo "Built $OUT/libdb_core.so"
  echo "For Android, rerun with: scripts/build_native.sh android"
fi