#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Build script for florialib using the Blaise Compiler.

TARGET="${1:-blaise}"

generate_toolkit_res() {
  if [ -d "toolkit/src/main/resources" ]; then
    echo "==> Generating embedded toolkit resource units..."
    python3 scripts/generate-toolkit-resources.py
  fi
}

build_tools() {
  echo "==> Building tools/ftml-embed..."
  (cd tools/ftml-embed && pasbuild compile --compiler "${BLAISE_BIN}")
}

install_tools() {
  build_tools
  mkdir -p "${HOME}/.local/bin"
  if [ -f "bin/ftml_embed" ]; then
    cp -f "bin/ftml_embed" "${HOME}/.local/bin/ftml_embed"
    chmod +x "${HOME}/.local/bin/ftml_embed"
    echo "==> Installed ftml_embed -> ${HOME}/.local/bin/ftml_embed"
  fi
}

# Locate the Blaise binary.
BLAISE_BIN="$(command -v blaise 2>/dev/null || true)"
if [ -z "${BLAISE_BIN}" ] || [ ! -x "${BLAISE_BIN}" ]; then
  if [ -x "${HOME}/.local/bin/blaise" ]; then
    BLAISE_BIN="${HOME}/.local/bin/blaise"
  elif [ -x "${HOME}/blaise/files/releases/v0.17.0-pre/blaise" ]; then
    BLAISE_BIN="${HOME}/blaise/files/releases/v0.17.0-pre/blaise"
  fi
fi

export LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LIBRARY_PATH:+:${LIBRARY_PATH}}"

if [ -z "${BLAISE_BIN}" ]; then
  echo "Error: Blaise compiler binary not found in PATH or ~/.local/bin/blaise" >&2
  exit 1
fi

case "${TARGET}" in
  res)
    generate_toolkit_res
    ;;
  blaise|compile)
    generate_toolkit_res
    echo "==> Compiling with Blaise Compiler (${BLAISE_BIN})..."
    if [ "${TARGET}" = "blaise" ]; then
      shift 1 || true
    fi
    pasbuild compile --compiler "${BLAISE_BIN}" "$@"
    ;;
  test)
    generate_toolkit_res
    echo "==> Running tests with Blaise Compiler (${BLAISE_BIN})..."
    shift 1 || true
    pasbuild test --compiler "${BLAISE_BIN}" "$@"
    ;;
  tools)
    build_tools
    ;;
  bench)
    echo "==> Compiling and running tools/bench..."
    shift 1 || true
    (cd tools/bench && pasbuild compile --compiler "${BLAISE_BIN}")
    ./bin/floria_bench "$@"
    ;;
  install)
    generate_toolkit_res
    echo "==> Installing to local Pasbuild repository..."
    shift 1 || true
    pasbuild install --compiler "${BLAISE_BIN}" "$@"
    install_tools
    ;;
  clean)
    echo "==> Cleaning target artifacts..."
    shift 1 || true
    pasbuild clean "$@"
    ;;
  fpc)
    echo "Error: the Free Pascal Compiler target is no longer supported; use ./build.sh blaise." >&2
    exit 1
    ;;
  *)
    echo "Error: unknown target '${TARGET}'." >&2
    echo "Usage: ./build.sh [blaise|test|install|tools|bench|clean|res]" >&2
    exit 2
    ;;
esac
