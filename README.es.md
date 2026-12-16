# sinfallas/base-python-uv

> 🌐 **Idioma / Language:** [English (`README.md`)](README.md) | **Español (Espejo 1:1)** | [Agentes IA (`llms.txt`)](llms.txt)

[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-python-uv?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![Image Size](https://img.shields.io/docker/image-size/sinfallas/base-python-uv/latest?style=flat&logo=docker)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64-informational)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![License: GPL-2.0-only](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/tecno-consultores/base-pyhton-uv/blob/main/LICENSE)
[![QA-11X Rule Zero](https://img.shields.io/badge/QA--11X-Non--Root%20%7C%20Offline--Ready-0db7ed)](https://github.com/tecno-consultores/qa-11x)

## 1. Propósito y Resumen Técnico

`sinfallas/base-python-uv` es una imagen Docker QA-11X multiarquitectura (`linux/amd64`, `linux/arm64`) y no-root (`10001:10001`) construida sobre Debian `slim-trixie`. Incluye `uv`, `ruff`, analizadores estrictos de tipado, seguridad, complejidad y mutación, pruebas de contratos Pact V4, evaluación de IA/LLM (`deepeval`), `pip-audit`, librerías OCR/PDF (`tesseract-ocr`, `pillow`, `pytesseract`, `pypdf`) y los binarios de seguridad offline `squawk`, `cosign` y `zizmor`. Está diseñada para ejecutarse sin red bajo `--network none --read-only --tmpfs /tmp:rw,exec,nosuid,nodev -u "$(id -u):$(id -g)"`.

Nota: El nombre canónico en Docker Hub es `sinfallas/base-python-uv`, mientras que el repositorio fuente en GitHub conserva su slug histórico `tecno-consultores/base-pyhton-uv`.

## 2. Etiquetas y Arquitecturas Soportadas

| Etiqueta | Python / SO Base | Arquitecturas | Notas / Canal |
| :--- | :--- | :--- | :--- |
| `latest`, `3.15` | Python `3.15` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Versión por defecto QA-11X actual |
| `3.14` | Python `3.14` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Rama activa soportada |
| `3.13` | Python `3.13` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Rama activa soportada |
| `3.12` | Python `3.12` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Rama activa soportada |
| `3.11` | Python `3.11` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Rama en mantenimiento de seguridad |

## 3. Cadena de Herramientas y Paquetes Preinstalados

* **Paquetes del SO:** `gnupg`, `build-essential`, `gettext`, `ca-certificates`, `curl`, `git`, `zip`, `unzip`, `wget`, `nano`, `tesseract-ocr`.
* **Binarios Rápidos Rust y Go de Seguridad:** `uv`, `uvx` (`ghcr.io/astral-sh/uv`), `ruff` (`ghcr.io/astral-sh/ruff`), `pyrefly`, `squawk` (linter zero-downtime para migraciones PostgreSQL 17), `cosign` (firma y verificación offline con sidecars `.cosign.bundle`), `zizmor` (auditoría offline de GitHub Actions).
* **Herramientas Python de QA y Seguridad:** `pytest`, `pytest-cov`, `pytest-asyncio`, `mypy`, `pyrefly`, `bandit`, `radon`, `mutmut`, `pip-audit`, `cyclonedx-bom` (`cyclonedx-py`).
* **Contratos, IA y OCR/PDF:** `deepeval` (`python < 3.16`), `pact-python` (`python < 3.16`), `pypdf`, `pillow`, `pytesseract`.
* **Núcleo de Empaquetado (Desempaquetado):** `pip>=26.3`, `setuptools>=82`, `wheel`, `dependency-groups`, `distlib`, `pyproject-hooks`, `resolvelib`.

## 4. Variables de Entorno, Permisos y HEALTHCHECK

| Ajuste | Valor por Defecto | Propósito |
| :--- | :--- | :--- |
| `USER` | `10001:10001` (`appuser`) | Ejecución no-root; soporta `-u "$(id -u):$(id -g)"` arbitrario |
| `HOME` | `/tmp` | Directorio home escribible bajo sistema de archivos `--read-only` |
| `UV_PYTHON_DOWNLOADS` | `never` | Bloquea descargas de Python en ejecución para determinismo offline |
| `UV_CACHE_DIR` | `/tmp/uv-cache` | Caché efímero no-root de `uv` |
| `UV_COMPILE_BYTECODE` / `UV_LINK_MODE` | `1` / `copy` | Entornos virtuales deterministas en bind mounts |
| `PYTHONDONTWRITEBYTECODE` / `PYTHONUNBUFFERED` | `1` / `1` | Workspaces limpios y logs CI sin búfer |
| `DEEPEVAL_TELEMETRY_OPT_OUT` | `YES` | Desactiva telemetría por defecto |
| `HEALTHCHECK` | `python3`, `uv`, `ruff`, `pyrefly`, `cyclonedx-py`, `pytest`, `squawk`, `cosign`, `zizmor` | Intervalo `30s`, timeout `10s`, `3` reintentos |

## 5. Inicio Rápido (`docker run` y `docker-compose.yml`)

### Lint, Tipado, Seguridad y Cobertura Offline (`>= 95%`)

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e COVERAGE_FILE=/tmp/.coverage \
  -e RUFF_CACHE_DIR=/tmp/ruff-cache \
  -v "$(pwd):/app:ro" \
  -w /app \
  sinfallas/base-python-uv:3.15 \
  bash -euo pipefail -c '
    ruff check src tests
    mypy --strict --cache-dir=/tmp/mypy src
    bandit -q -r src
    pytest --cov=src --cov-branch --cov-fail-under=95 tests
  '
```

### Servicio Mínimo en `docker-compose.yml`

```yaml
services:
  python-qa:
    image: sinfallas/base-python-uv:3.15
    restart: "no"
    network_mode: none
    read_only: true
    cap_drop:
      - ALL
    security_opt:
      - no-new-privileges:true
    tmpfs:
      - /tmp:rw,exec,nosuid,nodev
    environment:
      HOME: /tmp
      COVERAGE_FILE: /tmp/.coverage
      TZ: ${TZ:-UTC}
    volumes:
      - .:/app:ro
    working_dir: /app
```

## 6. Compilación Local, Validación Trimodal (`example/`) y Auditoría Trivy

Las 5 versiones de Python se construyen desde un único `Dockerfile` parametrizado mediante `docker-bake.hcl` (grupos `validate` y `release`, concurrencia por defecto `BAKE_JOBS=3`), con laboratorio offline trimodal (`virgin`/`nominal`/`degraded` + `squawk`/`cosign`/`zizmor` + Trivy `HIGH/CRITICAL = 0`):

```bash
# Previsualizar plan Bake y ejecutar validación IaC del Dockerfile
./build.sh --print
./build.sh --check

# Compilar, validar laboratorio offline trimodal (example/ + negativos + squawk/cosign/zizmor) + Trivy
./build.sh --local
./build.sh --local 3.15

# Validar sin sobrescribir etiquetas locales
./build.sh --validate-only 3.15

# Verificar compilación y ejecución en linux/arm64
./build.sh --arm64-check

# Ejecutar escaneo Trivy pineado directamente
docker run --rm --restart=no \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  -v qa11x_trivy_cache:/root/.cache/trivy \
  aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb \
  image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 sinfallas/base-python-uv:3.15
```

## 7. Código Fuente, Soporte, Autor y Licencia

* **Repositorio GitHub:** [https://github.com/tecno-consultores/base-pyhton-uv](https://github.com/tecno-consultores/base-pyhton-uv)
* **Docker Hub:** [https://hub.docker.com/r/sinfallas/base-python-uv](https://hub.docker.com/r/sinfallas/base-python-uv)
* **QA-11X Blueprints:** [https://github.com/tecno-consultores/qa-11x](https://github.com/tecno-consultores/qa-11x)
* **Autor:** Copyright (C) 2026 Jesus Palencia `<sinfallas@gmail.com>` (Creado en Tecno Consultores)
* **Licencia:** [GNU General Public License v2.0 only (GPL-2.0-only)](https://github.com/tecno-consultores/base-pyhton-uv/blob/main/LICENSE)
