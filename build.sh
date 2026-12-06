#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Build script for florialib supporting FPC and Blaise Compiler

TARGET="${1:-fpc}"

find_fpcres() {
  if command -v fpcres >/dev/null 2>&1; then
    command -v fpcres
  else
    local fpc_bin
    fpc_bin="$(command -v fpc 2>/dev/null || true)"
    if [ -n "${fpc_bin}" ] && [ -x "$(dirname "${fpc_bin}")/fpcres" ]; then
      echo "$(dirname "${fpc_bin}")/fpcres"
    elif [ -x "${HOME}/fpcup/files/fpc/bin/x86_64-linux/fpcres" ]; then
      echo "${HOME}/fpcup/files/fpc/bin/x86_64-linux/fpcres"
    fi
  fi
}

ensure_toolkit_res() {
  local tk_dir="floria-toolkit"
  [ -d "${tk_dir}/src/main/resources" ] || return 0

  local fpcres_bin=""
  local icon_res="${tk_dir}/src/main/pascal/ft_icons.res"
  local icon_dir="${tk_dir}/src/main/resources/icons"
  if [ -d "${icon_dir}" ]; then
    local rebuild_icons=0
    if [ ! -f "${icon_res}" ] || [ -n "$(find "${icon_dir}" -maxdepth 1 -name '*.svg' -newer "${icon_res}" -print -quit)" ]; then
      rebuild_icons=1
    fi
    if [ "${rebuild_icons}" -eq 1 ]; then
      fpcres_bin="${fpcres_bin:-$(find_fpcres)}"
      [ -n "${fpcres_bin}" ] || { echo "Error: fpcres binary not found" >&2; exit 1; }
      echo "==> Compiling SVG icon resources into ${icon_res}..."
      mkdir -p "${tk_dir}/target"
      local rc_file="${tk_dir}/target/ft_icons.rc"
      : > "${rc_file}"
      for svg in "${icon_dir}"/*.svg; do
        [ -e "${svg}" ] || continue
        local stem res_id
        stem="$(basename "${svg}" .svg)"
        res_id="FT_ICON_$(printf '%s' "${stem}" | tr '[:lower:]-' '[:upper:]_')"
        printf '%s RCDATA "../src/main/resources/icons/%s"\n' "${res_id}" "$(basename "${svg}")" >> "${rc_file}"
      done
      "${fpcres_bin}" -of res "${rc_file}" -o "${icon_res}"
    fi
  fi

  local theme_res="${tk_dir}/src/main/pascal/ft_themes.res"
  local theme_dir="${tk_dir}/src/main/resources/themes"
  if [ -d "${theme_dir}" ]; then
    local rebuild_themes=0
    if [ ! -f "${theme_res}" ] || [ -n "$(find "${theme_dir}" -maxdepth 1 -name '*.css' -newer "${theme_res}" -print -quit)" ]; then
      rebuild_themes=1
    fi
    if [ "${rebuild_themes}" -eq 1 ]; then
      fpcres_bin="${fpcres_bin:-$(find_fpcres)}"
      [ -n "${fpcres_bin}" ] || { echo "Error: fpcres binary not found" >&2; exit 1; }
      echo "==> Compiling CSS theme resources into ${theme_res}..."
      mkdir -p "${tk_dir}/target"
      local rc_file="${tk_dir}/target/ft_themes.rc"
      : > "${rc_file}"
      for css in "${theme_dir}"/*.css; do
        [ -e "${css}" ] || continue
        local stem res_id
        stem="$(basename "${css}" .css)"
        res_id="FT_THEME_$(printf '%s' "${stem}" | tr '[:lower:]-' '[:upper:]_')"
        printf '%s RCDATA "../src/main/resources/themes/%s"\n' "${res_id}" "$(basename "${css}")" >> "${rc_file}"
      done
      "${fpcres_bin}" -of res "${rc_file}" -o "${theme_res}"
    fi
  fi

  mkdir -p "${tk_dir}/target/units"
  [ -f "${icon_res}" ] && cp -f "${icon_res}" "${tk_dir}/target/units/"
  [ -f "${theme_res}" ] && cp -f "${theme_res}" "${tk_dir}/target/units/"
}

install_toolkit_res() {
  local tk_dir="floria-toolkit/src/main/pascal"
  local udir
  for udir in "${HOME}/.pasbuild/repository/floria-toolkit/"*/*/units; do
    [ -d "${udir}" ] || continue
    [ -f "${tk_dir}/ft_icons.res" ] && cp -f "${tk_dir}/ft_icons.res" "${udir}/"
    [ -f "${tk_dir}/ft_themes.res" ] && cp -f "${tk_dir}/ft_themes.res" "${udir}/"
  done
}

build_tools() {
  echo "==> Building tools/ftml-embed..."
  (cd tools/ftml-embed && pasbuild compile)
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

# Locate Blaise binary
BLAISE_BIN="$(which blaise 2>/dev/null || true)"
if [ -z "${BLAISE_BIN}" ] || [ ! -x "${BLAISE_BIN}" ]; then
  if [ -x "${HOME}/blaise/files/releases/v0.15.0-pre/blaise" ]; then
    BLAISE_BIN="${HOME}/blaise/files/releases/v0.15.0-pre/blaise"
  fi
fi

case "${TARGET}" in
  res)
    ensure_toolkit_res
    ;;
  blaise)
    ensure_toolkit_res
    if [ -z "${BLAISE_BIN}" ]; then
      echo "Error: Blaise compiler binary not found in PATH or ~/blaise/files/releases/v0.15.0-pre/blaise" >&2
      exit 1
    fi
    echo "==> Compiling with Blaise Compiler (${BLAISE_BIN})..."
    shift 1 || true
    pasbuild compile --compiler "${BLAISE_BIN}" "$@"
    ;;
  test)
    ensure_toolkit_res
    echo "==> Running tests with FPC..."
    shift 1 || true
    pasbuild test -p pic "$@"
    ;;
  tools)
    build_tools
    ;;
  install)
    ensure_toolkit_res
    echo "==> Installing to local Pasbuild repository..."
    shift 1 || true
    pasbuild install -p pic "$@"
    install_toolkit_res
    install_tools
    ;;
  clean)
    echo "==> Cleaning target artifacts..."
    shift 1 || true
    pasbuild clean "$@"
    ;;
  fpc|*)
    ensure_toolkit_res
    echo "==> Compiling with Free Pascal Compiler (FPC)..."
    if [ "${TARGET}" = "fpc" ]; then
      shift 1 || true
    fi
    pasbuild compile -p pic "$@"
    ;;
esac
