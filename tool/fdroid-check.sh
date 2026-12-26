#!/usr/bin/env bash
# Checks an F-Droid release APK the way F-Droid will look at it (issue #99):
#
#  1. It is unsigned. F-Droid's build server signs the APK itself, and a
#     build made without android/key.properties must not be signed with the
#     debug key. This also catches AGP's "dependency metadata" block, which
#     lives in the same APK Signing Block and which F-Droid rejects.
#  2. No class from Google Play services, Firebase, Play Core or Google's
#     analytics and transport libraries is in it.
#
# Usage: tool/fdroid-check.sh path/to/app-fdroid-release.apk
# Needs unzip; uses the Android SDK's dexdump (ANDROID_HOME or
# ANDROID_SDK_ROOT) to list the classes the APK defines.
set -euo pipefail

apk="${1:?usage: $0 path/to/app-fdroid-release.apk}"
[ -f "$apk" ] || { echo "No APK at $apk" >&2; exit 1; }
fail=0

# 1. Signatures: v1 (JAR) signature files, then the v2+ APK Signing Block.
if unzip -Z1 "$apk" | grep -Eq '^META-INF/[^/]+\.(RSA|DSA|EC|SF)$'; then
  echo "FAIL: $apk has v1 (JAR) signature files; F-Droid builds must be unsigned." >&2
  fail=1
fi
if LC_ALL=C grep -aq 'APK Sig Block 42' "$apk"; then
  echo "FAIL: $apk has an APK Signing Block (a v2+ signature or AGP's dependency metadata)." >&2
  fail=1
fi

# 2. Closed Google libraries, by the classes the APK defines.
blocked='^L(com/google/android/gms|com/google/firebase|com/google/android/play/core|com/google/android/play/integrity|com/google/android/datatransport|com/google/android/ump|com/google/android/recaptcha)/'
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
dexdump=""
if [ -n "$sdk" ] && [ -d "$sdk/build-tools" ]; then
  dexdump="$(ls -d "$sdk"/build-tools/*/dexdump 2>/dev/null | sort -V | tail -n 1 || true)"
fi
if [ -n "$dexdump" ]; then
  # dexdump reads only classes.dex from an APK, so unpack every classesN.dex.
  work="$(mktemp -d)"
  trap 'rm -rf "$work"' EXIT
  unzip -q -o "$apk" 'classes*.dex' -d "$work"
  classes="$(for dex in "$work"/classes*.dex; do "$dexdump" "$dex" 2>/dev/null; done \
    | sed -n "s/^ *Class descriptor *: '\(.*\)'$/\1/p")"
  if [ -z "$classes" ]; then
    echo "FAIL: dexdump listed no classes in $apk." >&2
    fail=1
  fi
  hits="$(printf '%s\n' "$classes" | grep -E "$blocked" || true)"
  if [ -n "$hits" ]; then
    echo "FAIL: $apk contains closed Google library classes:" >&2
    printf '%s\n' "$hits" | sed 's/^/  /' | head -n 20 >&2
    fail=1
  fi
  echo "Checked $(printf '%s\n' "$classes" | grep -c .) classes in $(ls "$work"/classes*.dex | wc -l) dex file(s) with $dexdump."
else
  echo "FAIL: dexdump not found (set ANDROID_HOME to an Android SDK with build-tools)." >&2
  fail=1
fi

if [ "$fail" -eq 0 ]; then
  echo "OK: $apk is unsigned and has no closed Google libraries."
fi
exit "$fail"
