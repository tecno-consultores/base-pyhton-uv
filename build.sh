#!/usr/bin/env bash
# Made by Sinfallas <sinfallas@yahoo.com>
# Licence: GPL-2

set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
  printf '\e[00;31mERROR: NO debe ser root.\e[00m\n' >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILDER_NAME="${BUILDER_NAME:-container-builder}"
BAKE_JOBS="${BAKE_JOBS:-3}"
CURRENT_DATE="${BUILD_DATE:-$(date -u +'%Y-%m-%dT%H:%M:%SZ')}"

MODE="push"
BAKE_ARGS=()

usage() {
  cat <<'EOF'
Uso: ./build.sh [opciones] [targets...]

Opciones:
  -j, --jobs N     Número máximo de construcciones simultáneas (por defecto: 3)
      --local      Construye para la arquitectura local con --load (sin push)
      --print      Muestra el plan resuelto de docker-bake.hcl sin construir
      --check      Ejecuta comprobaciones estáticas de Dockerfile/BuildKit
  -h, --help       Muestra esta ayuda

Ejemplos:
  ./build.sh                     Construye y publica todas las versiones (jobs=3)
  ./build.sh python-3-15         Construye y publica solo Python 3.15 y :latest
  ./build.sh --local python-3-15 Construye y carga en local solo Python 3.15
  BAKE_JOBS=2 ./build.sh         Sobrescribe concurrencia por variable de entorno
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -j | --jobs)
      if [[ $# -lt 2 ]]; then
        printf 'ERROR: %s requiere un valor numérico.\n' "$1" >&2
        exit 1
      fi
      BAKE_JOBS="$2"
      shift 2
      ;;
    --jobs=*)
      BAKE_JOBS="${1#*=}"
      shift
      ;;
    --local)
      MODE="local"
      shift
      ;;
    --print)
      MODE="print"
      shift
      ;;
    --check)
      MODE="check"
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      BAKE_ARGS+=("$1")
      shift
      ;;
  esac
done

if [[ ! "${BAKE_JOBS}" =~ ^[1-9][0-9]*$ ]]; then
  printf 'ERROR: BAKE_JOBS debe ser un entero positivo (recibido: %s).\n' "${BAKE_JOBS}" >&2
  exit 1
fi

host_platform() {
  case "$(uname -m)" in
    x86_64) printf 'linux/amd64\n' ;;
    aarch64 | arm64) printf 'linux/arm64\n' ;;
    *)
      printf 'ERROR: Arquitectura local no soportada: %s\n' "$(uname -m)" >&2
      return 1
      ;;
  esac
}

ensure_binfmt() {
  local arch
  arch="$(uname -m)"
  if [[ "${arch}" == "x86_64" && ! -f /proc/sys/fs/binfmt_misc/qemu-aarch64 ]]; then
    docker run --privileged --rm tonistiigi/binfmt --install arm64
  elif [[ "${arch}" == "aarch64" && ! -f /proc/sys/fs/binfmt_misc/qemu-x86_64 ]]; then
    docker run --privileged --rm tonistiigi/binfmt --install amd64
  fi
}

ensure_builder() {
  if docker buildx inspect "${BUILDER_NAME}" >/dev/null 2>&1; then
    docker buildx use "${BUILDER_NAME}"
    docker buildx inspect --bootstrap "${BUILDER_NAME}" >/dev/null
  else
    docker buildx create --name "${BUILDER_NAME}" --driver docker-container --bootstrap --use
  fi
}

cd "${SCRIPT_DIR}"
export BUILD_DATE="${CURRENT_DATE}"

case "${MODE}" in
  print)
    docker buildx bake --file docker-bake.hcl --jobs "${BAKE_JOBS}" --print "${BAKE_ARGS[@]}"
    ;;
  check)
    docker buildx bake --file docker-bake.hcl --jobs "${BAKE_JOBS}" --check "${BAKE_ARGS[@]}"
    ;;
  local)
    PLATFORM="$(host_platform)"
    ensure_builder
    docker buildx bake \
      --file docker-bake.hcl \
      --builder "${BUILDER_NAME}" \
      --jobs "${BAKE_JOBS}" \
      --set "*.platform=${PLATFORM}" \
      --load \
      "${BAKE_ARGS[@]}"
    printf 'finalizado (local: %s)...\n' "${PLATFORM}"
    ;;
  push)
    ensure_binfmt
    ensure_builder
    docker buildx bake \
      --file docker-bake.hcl \
      --builder "${BUILDER_NAME}" \
      --jobs "${BAKE_JOBS}" \
      --push \
      "${BAKE_ARGS[@]}"
    printf 'finalizado...\n'
    ;;
esac

exit 0
