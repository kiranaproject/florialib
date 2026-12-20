#!/usr/bin/env bash
# Cross-compile florialib modules for windows-x86_64 and run test suites
# under Wine or a QEMU/KVM Windows guest.
#
# Usage:
#   scripts/windows-test.sh build [module...]   Cross-compile test runners to target/windows/
#   scripts/windows-test.sh wine  [module...]   Cross-compile and run test runners under wine
#   scripts/windows-test.sh vm    [module...]   Cross-compile and run in a Windows VM over SSH
#   scripts/windows-test.sh clean               Remove target/windows/
#
# Default modules (cross-platform suite):
#   core path image dom text canvas svg gpu win32 toolkit ftml
# Also supports: floriajs

set -euo pipefail
shopt -s nullglob

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

find_blaise() {
  local bin="${BLAISE:-${PASBUILD_COMPILER:-}}"
  if [ -n "$bin" ] && [ -x "$bin" ]; then
    echo "$bin"
    return 0
  fi
  if command -v blaise >/dev/null 2>&1; then
    command -v blaise
    return 0
  fi
  if [ -x "${HOME}/.local/bin/blaise" ]; then
    echo "${HOME}/.local/bin/blaise"
    return 0
  fi
  return 1
}

find_wine() {
  local bin="${WINE:-}"
  if [ -n "$bin" ] && command -v "$bin" >/dev/null 2>&1; then
    command -v "$bin"
    return 0
  fi
  if command -v wine >/dev/null 2>&1; then
    command -v wine
    return 0
  fi
  if command -v wine64 >/dev/null 2>&1; then
    command -v wine64
    return 0
  fi
  return 1
}

die() {
  echo "windows-test: $*" >&2
  exit 1
}

BLAISE_BIN="$(find_blaise)" || die "Blaise compiler not found (set BLAISE or install ~/.local/bin/blaise)"
OUT="${ROOT}/target/windows"
UNIT_CACHE="${OUT}/units"

DEFAULT_MODULES=(core path image dom text canvas svg gpu win32 toolkit ftml)
ALL_UNIT_DIRS=(core path image dom text canvas svg gpu x11 win32 toolkit ftml)

FLORIAJS_ROOT="${FLORIAJS_DIR:-$(cd "${ROOT}/.." && pwd)/floriajs}"

UNIT_PATHS=()
for d in "${ALL_UNIT_DIRS[@]}"; do
  if [ -d "${ROOT}/${d}/src/main/pascal" ]; then
    UNIT_PATHS+=(--unit-path "${ROOT}/${d}/src/main/pascal")
  fi
done
if [ -d "${FLORIAJS_ROOT}/src/main/pascal" ]; then
  UNIT_PATHS+=(--unit-path "${FLORIAJS_ROOT}/src/main/pascal")
fi

module_root() {
  local m="$1"
  if [ "$m" = "floriajs" ]; then
    echo "${FLORIAJS_ROOT}"
  else
    echo "${ROOT}/${m}"
  fi
}

compile_exe() {
  local src="$1"
  local out_exe="$2"
  local extra_unit_dir="${3:-}"
  local log="${out_exe}.log"
  mkdir -p "$(dirname "$out_exe")" "${UNIT_CACHE}"

  local cmd=(
    "${BLAISE_BIN}"
    --target windows-x86_64
    --source "${src}"
    --unit-cache "${UNIT_CACHE}"
    "${UNIT_PATHS[@]}"
  )
  if [ -n "${extra_unit_dir}" ]; then
    cmd+=(--unit-path "${extra_unit_dir}")
  fi
  cmd+=(--output "${out_exe}")

  if ! "${cmd[@]}" > "${log}" 2>&1; then
    grep -v '^note:' "${log}" | tail -n 40 >&2 || true
    die "cross-compile failed for ${src} (see ${log})"
  fi
}

build_runner() {
  local m="$1"
  local mroot
  mroot="$(module_root "$m")"
  local runner="${mroot}/src/test/pascal/TestRunner.pas"
  [ -f "${runner}" ] || die "no TestRunner.pas found in ${mroot}/src/test/pascal"

  local out_exe="${OUT}/${m}/${m}-tests.exe"
  echo "==> [${m}] cross-compiling ${m}-tests.exe (windows-x86_64)..."
  compile_exe "${runner}" "${out_exe}" "${mroot}/src/test/pascal"
}

run_wine_module() {
  local m="$1"
  local wine_bin="$2"
  local mroot
  mroot="$(module_root "$m")"
  local exe="${OUT}/${m}/${m}-tests.exe"

  echo "==> [${m}] running ${m}-tests.exe under ${wine_bin}..."
  (
    cd "${mroot}"
    WINEDEBUG="${WINEDEBUG:--all}" \
    WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-mscoree,mshtml=}" \
    "${wine_bin}" "${exe}"
  )
}

run_vm_suite() {
  local port="${BLAISE_WINDOWS_SSH_PORT:-2222}"
  local guest_user="${BLAISE_WINDOWS_USER:-blaise}"
  local key="${BLAISE_WINDOWS_KEY:-${HOME}/.ssh/blaise_windows}"
  local guest_root='C:/florialib-test'
  [ -f "${key}" ] || die "no SSH key at ${key}"

  local ssh_opts=(
    -i "${key}"
    -o StrictHostKeyChecking=no
    -o UserKnownHostsFile=/dev/null
    -o LogLevel=ERROR
    -o ConnectTimeout=10
    -o ServerAliveInterval=30
    -o BatchMode=yes
  )

  ssh "${ssh_opts[@]}" -p "${port}" "${guest_user}@127.0.0.1" "exit 0" >/dev/null 2>&1 \
    || die "Windows guest not reachable on 127.0.0.1:${port}"

  local failed=()
  for m in "$@"; do
    build_runner "$m"
    local gdir="${guest_root}/${m}"
    ssh "${ssh_opts[@]}" -p "${port}" "${guest_user}@127.0.0.1" \
      "if not exist \"${gdir//\//\\}\" mkdir \"${gdir//\//\\}\"" >/dev/null
    scp -q "${ssh_opts[@]}" -P "${port}" "${OUT}/${m}/${m}-tests.exe" \
      "${guest_user}@127.0.0.1:${gdir}/"
    echo "==> [${m}] running in Windows VM..."
    if ! ssh "${ssh_opts[@]}" -p "${port}" "${guest_user}@127.0.0.1" \
      "cd /d ${gdir//\//\\} && ${m}-tests.exe"; then
      failed+=("$m")
    fi
  done

  if [ "${#failed[@]}" -gt 0 ]; then
    die "failed modules in VM: ${failed[*]}"
  fi
}

CMD="${1:-}"
shift || true

case "${CMD}" in
  clean)
    rm -rf "${OUT}"
    echo "Removed ${OUT}"
    ;;
  build)
    MODULES=("${DEFAULT_MODULES[@]}")
    [ $# -gt 0 ] && MODULES=("$@")
    for m in "${MODULES[@]}"; do
      build_runner "$m"
    done
    echo "Cross-compiled ${#MODULES[@]} module(s) into ${OUT}"
    ;;
  wine)
    WINE_BIN="$(find_wine)" || die "wine not found in PATH"
    MODULES=("${DEFAULT_MODULES[@]}")
    [ $# -gt 0 ] && MODULES=("$@")
    FAILED=()
    for m in "${MODULES[@]}"; do
      build_runner "$m"
      if ! run_wine_module "$m" "${WINE_BIN}"; then
        FAILED+=("$m")
      fi
    done
    if [ "${#FAILED[@]}" -gt 0 ]; then
      die "failed modules under wine: ${FAILED[*]}"
    fi
    echo "All ${#MODULES[@]} module(s) passed under Wine."
    ;;
  vm)
    MODULES=("${DEFAULT_MODULES[@]}")
    [ $# -gt 0 ] && MODULES=("$@")
    run_vm_suite "${MODULES[@]}"
    echo "All ${#MODULES[@]} module(s) passed in Windows VM."
    ;;
  *)
    sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
    exit 2
    ;;
esac
