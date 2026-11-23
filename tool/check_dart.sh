#!/usr/bin/env bash
# The standard check of the Dart code: `pnpm check:dart` (CI runs the same command).
# Runs each step in order, prints the time of each, stops at the first failure with its exit code.
# The Dart toolchain is the pinned one, found by tool/pinned.sh. `pub get` refuses any other version through
# the sdk range in pubspec.yaml.
set -uo pipefail
cd "$(dirname "$0")/.."

# An array, not a string: a repository path with spaces must stay one word.
pinned=(bash "$PWD/tool/pinned.sh")
dart() { "${pinned[@]}" dart "$@"; }

# The pinned Dart and a Chrome for the browser step must exist; say what is missing instead of failing in the middle.
dart --version >/dev/null 2>&1 || { dart --version >/dev/null; exit 127; }
# A CHROME_EXECUTABLE already set by the user wins; otherwise use the Chrome pinned.sh finds.
if [ -z "${CHROME_EXECUTABLE:-}" ]; then
  CHROME_EXECUTABLE="$("${pinned[@]}" chrome --print-path)" || exit 127
fi
export CHROME_EXECUTABLE

# Where the Dart code lives. Not `.`: the checkout also holds node_modules, build output and worktrees.
dirs=(packages tool)
# At most two test workers, as for every heavy local job.
workers=--concurrency=2

# Packages without Flutter: their tests run on the Dart VM and, tagged `web`, compiled to JS and Wasm in Chrome.
pure_packages=()
for pubspec in packages/*/pubspec.yaml; do
  grep -q 'sdk: flutter' "$pubspec" || pure_packages+=("$(dirname "$pubspec")")
done

vm_tests() { for d in "${pure_packages[@]}"; do (cd "$d" && [ ! -d test ] || dart test "$workers") || return 1; done; }
# Exit code 79 is "no test carries the tag": fine for a package with nothing to compare across targets,
# a failure for the packages that must run on every target.
packages_with_web_tests=(packages/ilchon_core)
web_tests() {
  local rc must
  for d in "${pure_packages[@]}"; do
    (cd "$d" && [ ! -d test ] || dart test "$workers" -p chrome -c dart2js,dart2wasm -t web)
    rc=$?
    must=0; [[ " ${packages_with_web_tests[*]} " == *" $d "* ]] && must=1
    if [ "$rc" -eq 79 ] && [ "$must" -eq 0 ]; then continue; fi
    [ "$rc" -eq 0 ] || return "$rc"
  done
}

STEPS=(
  "dart pub get --enforce-lockfile"
  "dart format --output=none --set-exit-if-changed ${dirs[*]}"
  "dart analyze --fatal-infos ${dirs[*]}"
  "dart run tool/check_arch.dart"
  "dart test $workers tool"
  vm_tests
  web_tests
)

names=(); secs=(); total_start=$SECONDS
summary() {
  echo; echo "Step times:"
  for i in "${!names[@]}"; do printf '  %4ss  %s\n' "${secs[$i]}" "${names[$i]}"; done
  printf '  %4ss  total\n' "$((SECONDS - total_start))"
}
for step in "${STEPS[@]}"; do
  echo; echo "=== $step"
  start=$SECONDS
  $step
  rc=$?
  names+=("$step"); secs+=("$((SECONDS - start))")
  if [ "$rc" -ne 0 ]; then summary; echo "FAILED: $step (exit $rc)"; exit "$rc"; fi
done
summary
