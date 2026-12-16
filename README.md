# sinfallas/base-python-uv

> 🌐 **Language / Idioma:** **English (Canonical)** | [Español (`README.es.md`)](README.es.md) | [AI Agents (`llms.txt`)](llms.txt)

[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-python-uv?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![Image Size](https://img.shields.io/docker/image-size/sinfallas/base-python-uv/latest?style=flat&logo=docker)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64-informational)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![License: GPL-2.0-only](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/tecno-consultores/base-pyhton-uv/blob/main/LICENSE)
[![QA-11X Rule Zero](https://img.shields.io/badge/QA--11X-Non--Root%20%7C%20Offline--Ready-0db7ed)](https://github.com/tecno-consultores/qa-11x)

## 1. Purpose and Technical Summary

`sinfallas/base-python-uv` is a multi-architecture (`linux/amd64`, `linux/arm64`), non-root (`10001:10001`) Python QA-11X Docker image built on Debian `slim-trixie`. It ships `uv`, `ruff`, strict typing/security/complexity/mutation analyzers, Pact V4 contract testing, AI/LLM evaluation tooling (`deepeval`), `pip-audit`, and OCR/PDF libraries (`tesseract-ocr`, `pillow`, `pytesseract`, `pypdf`). It is designed to run offline under `--network none --read-only --tmpfs /tmp:rw,exec,nosuid,nodev -u "$(id -u):$(id -g)"`.

Note: The canonical Docker Hub image name is `sinfallas/base-python-uv`, while the source GitHub repository preserves its historical slug `tecno-consultores/base-pyhton-uv`.

## 2. Supported Tags and Architectures

| Tag | Python / Base OS | Architectures | Notes / Channel |
| :--- | :--- | :--- | :--- |
| `latest`, `3.15` | Python `3.15` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Current QA-11X default |
| `3.14` | Python `3.14` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Active supported branch |
| `3.13` | Python `3.13` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Active supported branch |
| `3.12` | Python `3.12` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Active supported branch |
| `3.11` | Python `3.11` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Security maintenance branch |

## 3. Preinstalled Toolchain and Packages

* **OS Packages:** `gnupg`, `build-essential`, `gettext`, `ca-certificates`, `curl`, `git`, `zip`, `unzip`, `wget`, `nano`, `tesseract-ocr`.
* **Fast Rust & Go Security Binaries:** `uv`, `uvx` (`ghcr.io/astral-sh/uv`), `ruff` (`ghcr.io/astral-sh/ruff`), `pyrefly`, `squawk` (PostgreSQL 17 zero-downtime migration linter), `cosign` (offline detached `.cosign.bundle` signing/verification), `zizmor` (offline GitHub Actions security auditor).
* **QA & Security Python Tooling:** `pytest`, `pytest-cov`, `pytest-asyncio`, `mypy`, `pyrefly`, `bandit`, `radon`, `mutmut`, `pip-audit`, `cyclonedx-bom` (`cyclonedx-py`).
* **Contracts, AI & OCR/PDF:** `deepeval` (`python < 3.16`), `pact-python` (`python < 3.16`), `pypdf`, `pillow`, `pytesseract`.
* **Packaging Core (Debundled):** `pip>=26.3`, `setuptools>=82`, `wheel`, `dependency-groups`, `distlib`, `pyproject-hooks`, `resolvelib`.

## 4. Environment Variables, Permissions, and HEALTHCHECK

| Setting | Default Value | Purpose |
| :--- | :--- | :--- |
| `USER` | `10001:10001` (`appuser`) | Non-root execution; supports arbitrary `-u "$(id -u):$(id -g)"` |
| `HOME` | `/tmp` | Writable home under `--read-only` root filesystem |
| `UV_PYTHON_DOWNLOADS` | `never` | Blocks runtime Python downloads for air-gapped determinism |
| `UV_CACHE_DIR` | `/tmp/uv-cache` | Ephemeral non-root `uv` cache |
| `UV_COMPILE_BYTECODE` / `UV_LINK_MODE` | `1` / `copy` | Deterministic virtualenvs across bind mounts |
| `PYTHONDONTWRITEBYTECODE` / `PYTHONUNBUFFERED` | `1` / `1` | Clean workspaces and unbuffered CI logs |
| `DEEPEVAL_TELEMETRY_OPT_OUT` | `YES` | Disables telemetry by default |
| `HEALTHCHECK` | `python3`, `uv`, `ruff`, `pyrefly`, `cyclonedx-py`, `pytest`, `squawk`, `cosign`, `zizmor` | Interval `30s`, timeout `10s`, retries `3` |

## 5. Quickstart (`docker run` and `docker-compose.yml`)

### Air-Gapped Lint, Typecheck, Security, and Coverage (`>= 95%`)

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

### Minimal `docker-compose.yml` Service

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

## 6. Local Build, Validation (`example/`), and Trivy Audit

All 5 Python versions are built from a single parameterized `Dockerfile` via `docker-bake.hcl` (`validate` + `release` groups, default concurrency `BAKE_JOBS=3`):

```bash
# Preview resolved Bake plan and run Dockerfile IaC check
./build.sh --print
./build.sh --check

# Build, validate example/ (positive + negative + OCR/PDF + mutmut) + Trivy on host arch
./build.sh --local
./build.sh --local 3.15

# Validate without overwriting local tags
./build.sh --validate-only 3.15

# Verify linux/arm64 build and example/ execution
./build.sh --arm64-check

# Run pinned Trivy vulnerability scan directly
docker run --rm --restart=no \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  -v qa11x_trivy_cache:/root/.cache/trivy \
  aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb \
  image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 sinfallas/base-python-uv:3.15
```

## 7. Source Code, Support, Author, and License

* **GitHub Repository:** [https://github.com/tecno-consultores/base-pyhton-uv](https://github.com/tecno-consultores/base-pyhton-uv)
* **Docker Hub:** [https://hub.docker.com/r/sinfallas/base-python-uv](https://hub.docker.com/r/sinfallas/base-python-uv)
* **QA-11X Blueprints:** [https://github.com/tecno-consultores/qa-11x](https://github.com/tecno-consultores/qa-11x)
* **Author:** Copyright (C) 2026 Jesus Palencia `<sinfallas@gmail.com>` (Creado en Tecno Consultores)
* **License:** [GNU General Public License v2.0 only (GPL-2.0-only)](https://github.com/tecno-consultores/base-pyhton-uv/blob/main/LICENSE)
