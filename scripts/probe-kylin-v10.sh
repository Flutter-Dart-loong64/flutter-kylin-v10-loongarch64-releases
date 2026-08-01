#!/usr/bin/env bash
set -euo pipefail

section() {
  printf '\n== %s ==\n' "$1"
}

command_version() {
  local command_name=$1
  shift
  if command -v "$command_name" >/dev/null 2>&1; then
    printf '%-14s %s\n' "$command_name" "$("$@" 2>&1 | head -n 1)"
  else
    printf '%-14s missing\n' "$command_name"
  fi
}

section "System"
printf 'hostname: %s\n' "$(hostname)"
printf 'architecture: %s\n' "$(uname -m)"
printf 'kernel: %s\n' "$(uname -r)"
if [[ -r /etc/os-release ]]; then
  cat /etc/os-release
fi
if command -v lsb_release >/dev/null 2>&1; then
  lsb_release -a 2>/dev/null || true
fi

section "Old-world ABI"
arch=$(uname -m)
loader=$(readelf -l /bin/sh 2>/dev/null | sed -n 's/.*Requesting program interpreter: \(.*\)]/\1/p')
printf 'dynamic linker: %s\n' "${loader:-unknown}"
getconf GNU_LIBC_VERSION 2>/dev/null || true
if command -v dpkg >/dev/null 2>&1; then
  printf 'dpkg architecture: %s\n' "$(dpkg --print-architecture)"
fi
if command -v rpm >/dev/null 2>&1; then
  printf 'rpm architecture: %s\n' "$(rpm --eval '%{_arch}')"
fi

if [[ "$arch" != "loongarch64" ]]; then
  printf 'ERROR: expected uname -m to report loongarch64, got %s\n' "$arch" >&2
  exit 1
fi
if [[ "$loader" != "/lib64/ld.so.1" ]]; then
  printf 'ERROR: expected old-world dynamic linker /lib64/ld.so.1, got %s\n' "${loader:-unknown}" >&2
  exit 1
fi

section "Build tools"
command_version gcc gcc --version
command_version g++ g++ --version
command_version clang clang --version
command_version cmake cmake --version
command_version ninja ninja --version
command_version git git --version
command_version python3 python3 --version
command_version pkg-config pkg-config --version
command_version rustc rustc --version
command_version cargo cargo --version

section "Desktop development packages"
if command -v pkg-config >/dev/null 2>&1; then
  for package in gtk+-3.0 fontconfig epoxy x11; do
    if pkg-config --exists "$package"; then
      printf '%-14s %s\n' "$package" "$(pkg-config --modversion "$package")"
    else
      printf '%-14s missing\n' "$package"
    fi
  done
fi

section "CPU and GPU"
lscpu 2>/dev/null || true
if command -v lspci >/dev/null 2>&1; then
  lspci -nnk 2>/dev/null | grep -A4 -Ei 'vga|display|3d' || true
fi
ls -l /dev/dri 2>/dev/null || true
if [[ -n "${DISPLAY:-}" ]] && command -v glxinfo >/dev/null 2>&1; then
  glxinfo -B 2>/dev/null || true
fi

section "Capacity and desktop session"
free -h 2>/dev/null || true
df -h "$HOME"
printf 'DISPLAY=%s\n' "${DISPLAY:-}"
printf 'XDG_SESSION_TYPE=%s\n' "${XDG_SESSION_TYPE:-}"
printf 'XDG_CURRENT_DESKTOP=%s\n' "${XDG_CURRENT_DESKTOP:-}"

printf '\nPROBE_RESULT=ok\n'
