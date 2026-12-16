#!/usr/bin/env bash
# Made by Sinfallas <sinfallas@gmail.com>
# Licence: GPL-2.0-only

set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
  printf '\033[0;31mERROR: NO debe ejecutarse como root.\033[0m\n' >&2
  exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

readonly IMAGE_NAME="sinfallas/base-python-uv"
readonly BUILDER_NAME="${BUILDER_NAME:-container-builder}"
readonly BAKE_FILE="${SCRIPT_DIR}/docker-bake.hcl"
readonly DEFAULT_VERSIONS=(3.11 3.12 3.13 3.14 3.15)
readonly LATEST_VERSION="${LATEST_VERSION:-3.15}"
readonly PLATFORMS="${PLATFORMS:-linux/amd64,linux/arm64}"
readonly TRIVY_IMAGE="aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb"
readonly TRIVY_DB_REPOS="public.ecr.aws/aquasecurity/trivy-db:2,ghcr.io/aquasecurity/trivy-db:2,mirror.gcr.io/aquasec/trivy-db:2"
readonly TRIVY_JAVA_DB_REPOS="public.ecr.aws/aquasecurity/trivy-java-db:1,ghcr.io/aquasecurity/trivy-java-db:1,mirror.gcr.io/aquasec/trivy-java-db:1"

LOCAL_ONLY=0
VALIDATE_ONLY=0
ARM64_CHECK=0
PRINT_ONLY=0
CHECK_ONLY=0
BAKE_JOBS="${BAKE_JOBS:-3}"
SELECTED_VERSIONS=()

usage() {
  cat <<EOF
Uso: ${BASH_SOURCE[0]} [opciones] [versiones...]

Opciones:
  --local          Compila matriz en plataforma local, valida example/ + Trivy y etiqueta localmente sin publicar.
  --validate-only  Compila y valida example/ + Trivy sin etiquetar ni publicar.
  --arm64-check    Compila y valida linux/arm64 (versión ${LATEST_VERSION}) sin publicar.
  --print          Muestra el plan resuelto de docker-bake.hcl y sale.
  --check          Ejecuta docker buildx bake --check y trivy config sobre Dockerfile.
  -j, --jobs N     Concurrencia máxima de Bake (por defecto: ${BAKE_JOBS}).
  -h, --help       Muestra esta ayuda.

Versiones soportadas (opcional, por defecto todas): ${DEFAULT_VERSIONS[*]}

Ejemplos:
  ${BASH_SOURCE[0]} --check
  ${BASH_SOURCE[0]} --validate-only 3.15
  ${BASH_SOURCE[0]} --arm64-check
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --local)
      LOCAL_ONLY=1
      shift
      ;;
    --validate-only)
      VALIDATE_ONLY=1
      shift
      ;;
    --arm64-check)
      ARM64_CHECK=1
      shift
      ;;
    --print)
      PRINT_ONLY=1
      shift
      ;;
    --check)
      CHECK_ONLY=1
      shift
      ;;
    -j | --jobs)
      if [[ $# -lt 2 || ! "$2" =~ ^[1-9][0-9]*$ ]]; then
        printf '\033[0;31mERROR: --jobs requiere un entero positivo.\033[0m\n' >&2
        exit 1
      fi
      BAKE_JOBS="$2"
      shift 2
      ;;
    --jobs=*)
      val="${1#*=}"
      if [[ ! "$val" =~ ^[1-9][0-9]*$ ]]; then
        printf '\033[0;31mERROR: --jobs requiere un entero positivo.\033[0m\n' >&2
        exit 1
      fi
      BAKE_JOBS="$val"
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    3.11 | 3.12 | 3.13 | 3.14 | 3.15)
      SELECTED_VERSIONS+=("$1")
      shift
      ;;
    python-3-11 | python-3-12 | python-3-13 | python-3-14 | python-3-15)
      ver="${1#python-}"
      SELECTED_VERSIONS+=("${ver//-/.}")
      shift
      ;;
    *)
      printf '\033[0;31mERROR: Opción o versión desconocida: %s\033[0m\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "${#SELECTED_VERSIONS[@]}" -eq 0 ]]; then
  SELECTED_VERSIONS=("${DEFAULT_VERSIONS[@]}")
fi

PY_VERSIONS_CSV="$(IFS=,; printf '%s' "${SELECTED_VERSIONS[*]}")"
readonly LOCAL_ONLY VALIDATE_ONLY ARM64_CHECK PRINT_ONLY CHECK_ONLY BAKE_JOBS PY_VERSIONS_CSV

case "$(uname -m)" in
  x86_64 | amd64) HOST_PLATFORM="linux/amd64" ;;
  aarch64 | arm64) HOST_PLATFORM="linux/arm64" ;;
  *)
    printf '\033[0;31mERROR: Arquitectura de host no soportada: %s.\033[0m\n' "$(uname -m)" >&2
    exit 1
    ;;
esac
readonly HOST_PLATFORM

CREATED_BUILDER=0
limpiar_recursos_temporales() {
  local v
  for v in "${SELECTED_VERSIONS[@]}"; do
    docker image rm -f "${IMAGE_NAME}:validate-${v}" >/dev/null 2>&1 || true
  done
  docker image rm -f "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" >/dev/null 2>&1 || true
  if [[ "$CREATED_BUILDER" -eq 1 ]]; then
    docker buildx rm -f "$BUILDER_NAME" >/dev/null 2>&1 || true
    CREATED_BUILDER=0
  fi
}
trap limpiar_recursos_temporales EXIT

if ! docker info >/dev/null 2>&1 || ! docker buildx version >/dev/null 2>&1; then
  printf '\033[0;31mERROR: Docker o docker buildx no están disponibles.\033[0m\n' >&2
  exit 1
fi

if [[ ! -f "${SCRIPT_DIR}/Dockerfile" || ! -f "$BAKE_FILE" || ! -f "${SCRIPT_DIR}/example/pyproject.toml" ]]; then
  printf '\033[0;31mERROR: Faltan Dockerfile, docker-bake.hcl o example/pyproject.toml en %s.\033[0m\n' "$SCRIPT_DIR" >&2
  exit 1
fi

CURRENT_DATE="${BUILD_DATE:-$(date -u +'%Y-%m-%dT%H:%M:%SZ')}"
readonly CURRENT_DATE

auditar_trivy_config() {
  printf '\033[1;33m==> Auditando Dockerfile con Trivy config...\033[0m\n'
  docker run --rm --restart=no --network none \
    -v "${SCRIPT_DIR}:/src:ro" \
    "$TRIVY_IMAGE" config \
    --skip-check-update \
    --skip-version-check \
    --file-patterns 'dockerfile:^Dockerfile.*$' \
    --severity HIGH,CRITICAL \
    --exit-code 1 \
    /src
}

if [[ "$PRINT_ONLY" -eq 1 ]]; then
  env IMAGE="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" PY_VERSIONS="$PY_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --file "$BAKE_FILE" --print validate validate-arm64 release
  exit 0
fi

if [[ "$CHECK_ONLY" -eq 1 ]]; then
  env IMAGE="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" PY_VERSIONS="$PY_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --file "$BAKE_FILE" --check validate release
  auditar_trivy_config
  exit 0
fi

asegurar_builder() {
  local platforms_info
  if ! docker buildx inspect "$BUILDER_NAME" >/dev/null 2>&1; then
    docker buildx create --name "$BUILDER_NAME" --driver docker-container --bootstrap >/dev/null
    CREATED_BUILDER=1
  fi
  platforms_info="$(docker buildx inspect --bootstrap "$BUILDER_NAME")"
  if [[ "$platforms_info" != *"linux/arm64"* || "$platforms_info" != *"linux/amd64"* ]]; then
    docker run --privileged --rm tonistiigi/binfmt --install all
    docker buildx inspect --bootstrap "$BUILDER_NAME" >/dev/null
  fi
}

validar_imagen() {
  local py_ver="$1"
  local test_tag="$2"
  local expected_arch="${3:-}"
  local host_uid host_gid source_label
  host_uid="$(id -u)"
  host_gid="$(id -g)"

  printf '\033[1;33m==> Validando %s (Python %s, UID 10001, --network none --read-only, example/ + negativos)...\033[0m\n' "$test_tag" "$py_ver"
  source_label="$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.source"}}' "$test_tag")"
  if [[ "$source_label" != "https://github.com/tecno-consultores/base-pyhton-uv" ]]; then
    printf '\033[0;31mERROR: Label oci.source inesperado: %s\033[0m\n' "$source_label" >&2
    exit 1
  fi

  docker run --rm --restart=no --network none --read-only \
    --tmpfs /tmp:rw,exec,nosuid,nodev \
    -e "EXPECTED_PY=${py_ver}" \
    -e "EXPECTED_ARCH=${expected_arch}" \
    "$test_tag" bash -euo pipefail -c '
      [[ "$(id -u)" -eq 10001 ]]
      if [[ -n "${EXPECTED_ARCH}" ]]; then
        [[ "$(uname -m)" == "${EXPECTED_ARCH}" ]]
      fi
      py_out="$(python3 --version)"
      [[ "$py_out" == "Python ${EXPECTED_PY}."* ]]
      uv --version >/dev/null
      ruff --version >/dev/null
      pyrefly --version >/dev/null
      cyclonedx-py --version >/dev/null
      pytest --version >/dev/null
      squawk --version >/dev/null
      cosign version >/dev/null
      zizmor --version >/dev/null
    '

  docker run --rm --restart=no --network none --read-only \
    --tmpfs /tmp:rw,exec,nosuid,nodev \
    -u "${host_uid}:${host_gid}" \
    -e HOME=/tmp \
    -e COVERAGE_FILE=/tmp/.coverage \
    -e RUFF_CACHE_DIR=/tmp/ruff-cache \
    -e UV_CACHE_DIR=/tmp/uv-cache \
    -e MYPY_CACHE_DIR=/tmp/mypy-cache \
    -e "HOST_ARCH=$(uname -m)" \
    -v "${SCRIPT_DIR}/example:/src:ro" \
    "$test_tag" bash -euo pipefail -c '
      cp -a /src/. /tmp/work
      cd /tmp/work
      ruff check src tests/test_calculator.py tests/test_tooling_runtime.py
      ruff format --check src tests/test_calculator.py tests/test_tooling_runtime.py
      mypy --strict --cache-dir=/tmp/mypy-cache src tests/test_calculator.py tests/test_tooling_runtime.py
      pyrefly check --search-path src src/qa_smoke/calculator.py tests/test_calculator.py
      cyclonedx-py environment --of JSON -o /tmp/sbom.cdx.json
      [[ -s /tmp/sbom.cdx.json ]]
      bandit -q -r src
      radon_out="$(radon cc -s -n B src)"
      if [[ -n "$radon_out" ]]; then
        printf "ERROR: radon detectó complejidad >= B:\n%s\n" "$radon_out" >&2
        exit 1
      fi
      pytest --cov=src --cov-branch --cov-fail-under=95 --cov-report=xml:/tmp/coverage.xml tests/test_calculator.py tests/test_tooling_runtime.py
      [[ -s /tmp/coverage.xml ]]
      if [[ "$(uname -m)" == "${HOST_ARCH}" ]]; then
        mkdir -p /tmp/mutmut-work
        cp -a /tmp/work/. /tmp/mutmut-work/
        (cd /tmp/mutmut-work && PYTHONPATH=src mutmut run --max-children 1 >/dev/null)
      fi
      if bandit -q tests/negative_fixtures/bad_security.py >/dev/null 2>&1; then
        echo "ERROR: bandit no falló con bad_security.py" >&2
        exit 1
      fi
      if mypy --strict --cache-dir=/tmp/mypy-cache tests/negative_fixtures/bad_types.py >/dev/null 2>&1; then
        echo "ERROR: mypy no falló con bad_types.py" >&2
        exit 1
      fi
      if pyrefly check tests/negative_fixtures/bad_types.py >/dev/null 2>&1; then
        echo "ERROR: pyrefly no falló con bad_types.py" >&2
        exit 1
      fi
      if ruff check tests/negative_fixtures/bad_style.py >/dev/null 2>&1; then
        echo "ERROR: ruff no falló con bad_style.py" >&2
        exit 1
      fi
      # Offline Wave 5 trimodal probes: virgin (empty SQL), nominal (safe SQL + cosign sign/verify), degraded (bad SQL + tampered cosign)
      mkdir -p /tmp/w5-smoke
      : > /tmp/w5-smoke/virgin.sql
      squawk --pg-version 17 --reporter json /tmp/w5-smoke/virgin.sql >/tmp/w5-smoke/virgin.json
      grep -q "^\[\]$" /tmp/w5-smoke/virgin.json
      printf "CREATE INDEX idx_users_email ON users (email);\n" > /tmp/w5-smoke/bad.sql
      printf "SET lock_timeout = '\''5s'\'';\nSET statement_timeout = '\''30s'\'';\nCREATE INDEX CONCURRENTLY IF NOT EXISTS idx_users_email ON users (email);\n" > /tmp/w5-smoke/good.sql
      if squawk --pg-version 17 --reporter json /tmp/w5-smoke/bad.sql >/tmp/w5-smoke/bad.json 2>&1; then
        echo "ERROR: squawk no detectó CREATE INDEX sin CONCURRENTLY" >&2
        exit 1
      fi
      grep -q "require-concurrent-index-creation" /tmp/w5-smoke/bad.json
      squawk --pg-version 17 --reporter json /tmp/w5-smoke/good.sql >/tmp/w5-smoke/good.json
      (
        cd /tmp/w5-smoke
        COSIGN_PASSWORD="" cosign generate-key-pair >/dev/null 2>&1
        cosign signing-config create --out signing_config.json >/dev/null 2>&1
        printf "{\"ok\":true}\n" > artifact.json
        COSIGN_PASSWORD="" cosign sign-blob \
          --key cosign.key \
          --signing-config signing_config.json \
          --bundle artifact.json.cosign.bundle \
          artifact.json >/dev/null
        cosign verify-blob \
          --key cosign.pub \
          --bundle artifact.json.cosign.bundle \
          --insecure-ignore-tlog=true \
          artifact.json >/dev/null
        printf "{\"ok\":false}\n" > tampered.json
        if cosign verify-blob \
          --key cosign.pub \
          --bundle artifact.json.cosign.bundle \
          --insecure-ignore-tlog=true \
          tampered.json >/dev/null 2>&1; then
          echo "ERROR: cosign verify-blob aceptó un artefacto alterado" >&2
          exit 1
        fi
      )
      zizmor --version >/dev/null
    '

  printf '\033[1;33m==> Auditando %s con Trivy image (HIGH/CRITICAL = 0)...\033[0m\n' "$test_tag"
  docker run --rm --restart=no \
    -v /var/run/docker.sock:/var/run/docker.sock:ro \
    -v qa11x_trivy_cache:/root/.cache/trivy \
    "$TRIVY_IMAGE" image \
    --skip-version-check \
    --db-repository "$TRIVY_DB_REPOS" \
    --java-db-repository "$TRIVY_JAVA_DB_REPOS" \
    --severity HIGH,CRITICAL \
    --ignore-unfixed \
    --exit-code 1 \
    "$test_tag"
}

asegurar_builder
auditar_trivy_config

if [[ "$ARM64_CHECK" -eq 1 ]]; then
  printf '\033[1;34m==> [ARM64] Compilando y validando Python %s (linux/arm64)...\033[0m\n' "$LATEST_VERSION"
  env IMAGE="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
    PLATFORMS="$PLATFORMS" PY_VERSIONS="$PY_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
    docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate-arm64
  validar_imagen "$LATEST_VERSION" "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" "aarch64"
  printf '\033[1;32m✔ Validación linux/arm64 completada con éxito.\033[0m\n'
  exit 0
fi

printf '\033[1;34m==> [1/3] Compilando Python %s en %s con docker buildx bake (jobs=%s)...\033[0m\n' "${SELECTED_VERSIONS[*]}" "$HOST_PLATFORM" "$BAKE_JOBS"
env IMAGE="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
  PLATFORMS="$PLATFORMS" PY_VERSIONS="$PY_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate

printf '\033[1;34m==> [2/3] Validando Python %s...\033[0m\n' "${SELECTED_VERSIONS[*]}"
for ver in "${SELECTED_VERSIONS[@]}"; do
  validar_imagen "$ver" "${IMAGE_NAME}:validate-${ver}"
done

if [[ "$LOCAL_ONLY" -eq 1 ]]; then
  for ver in "${SELECTED_VERSIONS[@]}"; do
    docker tag "${IMAGE_NAME}:validate-${ver}" "${IMAGE_NAME}:${ver}"
    if [[ "$ver" == "$LATEST_VERSION" ]]; then
      docker tag "${IMAGE_NAME}:validate-${ver}" "${IMAGE_NAME}:latest"
    fi
  done
  printf '\033[1;32m✔ Imágenes locales certificadas y etiquetadas (%s).\033[0m\n' "${SELECTED_VERSIONS[*]}"
  exit 0
fi

if [[ "$VALIDATE_ONLY" -eq 1 ]]; then
  printf '\033[1;32m✔ Validación local completada (--validate-only).\033[0m\n'
  exit 0
fi

printf '\033[1;34m==> [2.5/3] Validación previa linux/arm64 (Python %s) antes de publicar...\033[0m\n' "$LATEST_VERSION"
env IMAGE="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
  PLATFORMS="$PLATFORMS" PY_VERSIONS="$PY_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" validate-arm64
validar_imagen "$LATEST_VERSION" "${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}" "aarch64"

printf '\033[1;34m==> [3/3] Publicando Python %s multi-arch (%s)...\033[0m\n' "${SELECTED_VERSIONS[*]}" "$PLATFORMS"
env IMAGE="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" \
  PLATFORMS="$PLATFORMS" PY_VERSIONS="$PY_VERSIONS_CSV" LATEST_VERSION="$LATEST_VERSION" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --jobs "$BAKE_JOBS" --push release

printf '\033[1;32mfinalizado...\033[0m\n'
exit 0
