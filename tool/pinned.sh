#!/usr/bin/env bash
# Runs the pinned Dart, Flutter or Chrome: `bash tool/pinned.sh <dart|flutter|chrome> [args...]`.
# Dart and Flutter come from $ILCHON_DART / $ILCHON_FLUTTER_ROOT, else the Flutter SDK named in .fvmrc
# from the fvm cache, else PATH. `chrome --print-path` prints the Chrome executable to use and nothing else.
# Exit 64: unknown tool. Exit 127: the tool is not installed (stderr says what to install).
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

pin="$(sed -n 's/.*"flutter" *: *"\([^"]*\)".*/\1/p' "$root/.fvmrc" 2>/dev/null)"
fvm_root="${FVM_CACHE_PATH:-$HOME/fvm}/versions/$pin"

# Prints the first executable among the arguments; a name without a slash is looked up on PATH.
first_executable() {
  for candidate in "$@"; do
    case "$candidate" in */*|"") ;; *) candidate="$(type -P "$candidate")" ;; esac
    if [ -n "$candidate" ] && [ -x "$candidate" ] && [ ! -d "$candidate" ]; then printf '%s\n' "$candidate"; return 0; fi
  done
  return 1
}

find_dart() {
  first_executable \
    "${ILCHON_DART:-}" \
    "${ILCHON_FLUTTER_ROOT:+$ILCHON_FLUTTER_ROOT/bin/cache/dart-sdk/bin/dart}" \
    "${pin:+$fvm_root/bin/cache/dart-sdk/bin/dart}" \
    "$(command -v dart 2>/dev/null)"
}

find_flutter() {
  first_executable \
    "${ILCHON_FLUTTER_ROOT:+$ILCHON_FLUTTER_ROOT/bin/flutter}" \
    "${pin:+$fvm_root/bin/flutter}" \
    "$(command -v flutter 2>/dev/null)"
}

find_chrome() {
  local names=(google-chrome google-chrome-stable chromium chromium-browser) name found=()
  for name in "${names[@]}"; do found+=("$(command -v "$name" 2>/dev/null)"); done
  first_executable \
    "${ILCHON_CHROME:-}" \
    "${found[@]}" \
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
}

tool="${1:-}"
[ "$#" -gt 0 ] && shift
case "$tool" in
  dart)
    if [ -n "${ILCHON_DART:-}" ] && { [ ! -x "$ILCHON_DART" ] || [ -d "$ILCHON_DART" ]; }; then
      echo "pinned: ILCHON_DART is not executable: $ILCHON_DART" >&2; exit 127
    fi
    bin="$(find_dart)" || { echo "pinned: no Dart SDK. Install Flutter ${pin:-from .fvmrc} with fvm, or set ILCHON_DART to its bin/cache/dart-sdk/bin/dart." >&2; exit 127; }
    exec "$bin" "$@" ;;
  flutter)
    bin="$(find_flutter)" || { echo "pinned: no Flutter SDK. Install Flutter ${pin:-from .fvmrc} with fvm, or set ILCHON_FLUTTER_ROOT to its folder." >&2; exit 127; }
    exec "$bin" "$@" ;;
  chrome)
    bin="$(find_chrome)" || { echo "pinned: no Chrome. Install Chrome or Chromium, or set ILCHON_CHROME to a Chrome executable." >&2; exit 127; }
    if [ "${1:-}" = "--print-path" ]; then printf '%s\n' "$bin"; exit 0; fi
    exec "$bin" "$@" ;;
  *)
    echo "pinned: unknown tool '$tool'. Usage: bash tool/pinned.sh <dart|flutter|chrome> [args...]" >&2
    exit 64 ;;
esac
