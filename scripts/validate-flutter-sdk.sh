#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'Usage: %s /path/to/flutter\n' "$0" >&2
  exit 2
}

[[ $# -eq 1 ]] || usage
flutter_root=$(readlink -f "$1")
flutter_bin="$flutter_root/bin/flutter"

if [[ ! -x "$flutter_bin" ]]; then
  printf 'Flutter executable not found: %s\n' "$flutter_bin" >&2
  exit 1
fi
if [[ ! -d "$flutter_root/.git" ]]; then
  printf 'Flutter SDK is missing required .git metadata: %s\n' "$flutter_root" >&2
  exit 1
fi

export PATH="$flutter_root/bin:$PATH"
export FLUTTER_GIT_URL="https://github.com/Flutter-Dart-loong64/flutter.git"
export CI=true

flutter config --no-analytics >/dev/null
flutter config --enable-linux-desktop >/dev/null
flutter --version --no-version-check
dart --version
flutter doctor -v --no-version-check || true

loader_of() {
  readelf -l "$1" 2>/dev/null | sed -n 's/.*Requesting program interpreter: \(.*\)]/\1/p'
}

require_oldworld_loader() {
  local binary=$1
  local loader
  loader=$(loader_of "$binary")
  if [[ "$loader" != "/lib64/ld.so.1" ]]; then
    printf 'Unexpected loader for %s: %s\n' "$binary" "${loader:-none}" >&2
    exit 1
  fi
}

require_oldworld_loader "$flutter_root/bin/cache/dart-sdk/bin/dart"
for mode in linux-loong64 linux-loong64-profile linux-loong64-release; do
  artifact_dir="$flutter_root/bin/cache/artifacts/engine/$mode"
  if [[ ! -d "$artifact_dir" ]]; then
    printf 'Missing engine artifact directory: %s\n' "$artifact_dir" >&2
    exit 1
  fi
  if find "$artifact_dir" -maxdepth 1 -type f \( -name 'libstdc++.so*' -o -name 'libgcc_s.so*' \) | grep -q .; then
    printf 'Unexpected bundled GCC runtime in %s\n' "$artifact_dir" >&2
    exit 1
  fi
done
require_oldworld_loader "$flutter_root/bin/cache/artifacts/engine/linux-loong64-release/gen_snapshot"

if [[ -n "${WORK_DIR:-}" ]]; then
  work_dir=$(readlink -m "$WORK_DIR")
  mkdir -p "$work_dir"
  cleanup=false
else
  work_dir=$(mktemp -d "${TMPDIR:-/tmp}/flutter-kylin-v10.XXXXXX")
  cleanup=true
fi

cleanup_work_dir() {
  if [[ "$cleanup" == true && "${KEEP_WORK:-0}" != 1 ]]; then
    rm -rf "$work_dir"
  else
    printf 'Validation workspace kept at %s\n' "$work_dir"
  fi
}
trap cleanup_work_dir EXIT

cd "$work_dir"
flutter create --platforms=linux kylin_v10_smoke
cd kylin_v10_smoke

for mode in debug profile release; do
  flutter build linux "--$mode" --target-platform linux-loong64 --no-version-check
done

for mode in debug profile release; do
  bundle="$PWD/build/linux/loong64/$mode/bundle"
  runner="$bundle/kylin_v10_smoke"
  if [[ ! -x "$runner" ]]; then
    printf '%s runner not found: %s\n' "$mode" "$runner" >&2
    exit 1
  fi
  require_oldworld_loader "$runner"

  if find "$bundle" -type f \( -name 'libstdc++.so*' -o -name 'libgcc_s.so*' \) | grep -q .; then
    printf '%s bundle contains an unexpected GCC runtime\n' "$mode" >&2
    exit 1
  fi
done

release_bundle="$PWD/build/linux/loong64/release/bundle"
runner="$release_bundle/kylin_v10_smoke"
readelf -d "$runner" | grep -E 'RUNPATH|RPATH'
ldd -r "$runner"
ldd -r "$release_bundle/lib/libflutter_linux_gtk.so"

if [[ -n "${DISPLAY:-}" ]]; then
  for mode in debug profile release; do
    runner="$PWD/build/linux/loong64/$mode/bundle/kylin_v10_smoke"
    runtime_log="$work_dir/$mode-runtime.log"
    "$runner" >"$runtime_log" 2>&1 &
    app_pid=$!
    sleep 10
    if ! kill -0 "$app_pid" 2>/dev/null; then
      wait "$app_pid" || true
      cat "$runtime_log" >&2
      printf '%s application exited before the runtime check completed\n' "$mode" >&2
      exit 1
    fi
    kill "$app_pid"
    wait "$app_pid" || true
    printf '%s application remained active for 10 seconds on DISPLAY=%s\n' "$mode" "$DISPLAY"
  done
else
  printf 'DISPLAY is not set; GUI runtime check was skipped\n'
fi

printf 'VALIDATION_RESULT=ok\n'
