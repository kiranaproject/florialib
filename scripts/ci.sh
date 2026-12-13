#!/usr/bin/env bash
# Reproducible local/CI check for florialib.
#
# Requirements:
#   - Blaise Compiler (0.16.0+)
#   - Pasbuild 1.11+
#   - python3
#
# CI should export FLORIA_REQUIRE_DISPLAY=1 and FLORIA_REQUIRE_GL=1 after
# provisioning Xvfb and a software OpenGL implementation (Mesa llvmpipe).

set -euo pipefail

cd "$(dirname "$0")/.."

export FLORIA_REQUIRE_DISPLAY="${FLORIA_REQUIRE_DISPLAY:-0}"
export FLORIA_REQUIRE_GL="${FLORIA_REQUIRE_GL:-0}"
# If the runner needs Mesa's software GL, set LIBGL_ALWAYS_SOFTWARE=1
# explicitly. Do not force it here: some Mesa/EGL versions crash during
# context teardown when software rendering is forced globally.

for tool in pasbuild python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "error: required tool not found: ${tool}" >&2
    exit 1
  fi
done

echo "==> Repository consistency checks"
python3 scripts/check-repo.py

echo "==> Clean build and test suite"
./build.sh clean
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null 2>&1; then
  xvfb-run -a ./build.sh test
else
  ./build.sh test
fi

echo "==> Installing units to the local Pasbuild repository"
./build.sh install

echo "==> All checks passed"
