#!/usr/bin/env bash
# Fails if a release APK is larger than its limit. Run it after the release build in README.md.
# If the app has to grow, raise the limit in the same pull request and say why.
set -euo pipefail

folder="${1:-build/app/outputs/flutter-apk}"
failed=0

check() {
  local file="$folder/app-$1-release.apk" limit=$2 size
  size=$(wc -c < "$file")
  printf '%-12s %5d kB of %5d kB\n' "$1" $((size / 1000)) "$limit"
  if ((size > limit * 1000)); then
    echo "::error::The $1 app is larger than its limit"
    failed=1
  fi
}

check arm64-v8a 17000
check armeabi-v7a 14300
check x86_64 18300
exit "$failed"
