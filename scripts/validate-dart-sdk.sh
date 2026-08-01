#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'Usage: %s /path/to/flutter\n' "$0" >&2
  exit 2
}

[[ $# -eq 1 ]] || usage
flutter_root=$(readlink -f "$1")
dart_sdk="$flutter_root/bin/cache/dart-sdk"
dart="$dart_sdk/bin/dart"
dartaotruntime="$dart_sdk/bin/dartaotruntime"

if [[ ! -x "$dart" || ! -x "$dartaotruntime" ]]; then
  printf 'Dart SDK executables were not found under %s\n' "$dart_sdk" >&2
  exit 1
fi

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

require_oldworld_loader "$dart"
require_oldworld_loader "$dartaotruntime"

if [[ -n "${WORK_DIR:-}" ]]; then
  work_dir=$(readlink -m "$WORK_DIR")
  mkdir -p "$work_dir"
  cleanup=false
else
  work_dir=$(mktemp -d "${TMPDIR:-/tmp}/dart-kylin-v10.XXXXXX")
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

cat > "$work_dir/workload.dart" <<'EOF'
import 'dart:isolate';

int checksum(int seed) {
  var value = seed;
  for (var index = 0; index < 500000; index++) {
    value = ((value * 1664525 + 1013904223) ^ (value >> 7)) & 0x7fffffff;
  }
  return value;
}

Future<void> main() async {
  final results = await Future.wait(
    List.generate(4, (index) => Isolate.run(() => checksum(index + 1))),
  );
  print(results.fold<int>(0, (sum, value) => sum + value));
}
EOF

cd "$work_dir"
jit_output=$($dart workload.dart)

$dart compile aot-snapshot workload.dart -o workload.aot
aot_output=$($dartaotruntime workload.aot)

$dart compile exe workload.dart -o workload
require_oldworld_loader "$work_dir/workload"
exe_output=$($work_dir/workload)

if [[ "$jit_output" != "$aot_output" || "$jit_output" != "$exe_output" ]]; then
  printf 'JIT/AOT result mismatch: jit=%s aot=%s exe=%s\n' "$jit_output" "$aot_output" "$exe_output" >&2
  exit 1
fi

iterations=${STRESS_ITERATIONS:-20}
for ((iteration = 1; iteration <= iterations; iteration++)); do
  output=$($dartaotruntime workload.aot)
  if [[ "$output" != "$jit_output" ]]; then
    printf 'AOT stress iteration %d returned %s, expected %s\n' "$iteration" "$output" "$jit_output" >&2
    exit 1
  fi
done

printf 'Dart JIT, AOT snapshot, and executable result: %s\n' "$jit_output"
printf 'AOT stress iterations: %d\n' "$iterations"
printf 'DART_VALIDATION_RESULT=ok\n'
