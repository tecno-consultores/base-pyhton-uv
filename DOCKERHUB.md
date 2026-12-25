# sinfallas/base-python-uv

[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-python-uv?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64-informational)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![Non-Root](https://img.shields.io/badge/User-10001%3A10001%20non--root-brightgreen)](https://hub.docker.com/r/sinfallas/base-python-uv)
[![License: GPL-2.0-only](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/tecno-consultores/base-pyhton-uv/blob/main/LICENSE)
[![Docs](https://img.shields.io/badge/Docs-EN%20%7C%20ES-0db7ed)](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/)

A ready-to-use, non-root, multi-architecture **Python** container image on Debian `slim-trixie` preloaded with **`uv`**, **`ruff`**, **`pytest`**, **`mypy`**, **`pyrefly`**, **`bandit`**, **`mutmut`**, **`cosign`**, **`squawk`**, **`zizmor`**, and OCR/PDF libraries — so you can lint, test, audit, or build Python projects without installing anything on your machine.

**Works 100% standalone** in any local project, Docker Compose file, or CI/CD pipeline (GitHub Actions, GitLab CI, Bitbucket, Jenkins). It is also used as an official execution image by the [QA-11X](https://docs-11x.tecnoconsultores.net/qa-11x/) ecosystem, though **no QA-11X setup is required**.

---

## Quick Start (Standalone Usage)

### 1. Run lint, typecheck, and tests on your current project

```bash
docker run --rm \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -v "$(pwd):/app" \
  -w /app \
  sinfallas/base-python-uv:latest \
  bash -euo pipefail -c "ruff check . && mypy src && pytest"
```

### 2. Open an interactive shell (or use `uv`)

```bash
docker run --rm -it \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -v "$(pwd):/app" \
  -w /app \
  sinfallas/base-python-uv:latest
```

### 3. Optional: Hardened offline / read-only mode (CI & air-gapped environments)

```bash
docker run --rm --restart=no --network none --read-only \
  --cap-drop=ALL --security-opt=no-new-privileges:true \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e COVERAGE_FILE=/tmp/.coverage \
  -e RUFF_CACHE_DIR=/tmp/ruff-cache \
  -v "$(pwd):/app:ro" \
  -w /app \
  sinfallas/base-python-uv:3.15 \
  bash -euo pipefail -c "ruff check src tests && bandit -q -r src && pytest --cov=src tests"
```

---

## Supported Tags & Architectures

| Tag | Python / Base OS | Architectures | Channel |
| :--- | :--- | :--- | :--- |
| `latest`, `3.15` | Python `3.15` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Current default |
| `3.14` | Python `3.14` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Active supported branch |
| `3.13` | Python `3.13` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Active supported branch |
| `3.12` | Python `3.12` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Active supported branch |
| `3.11` | Python `3.11` (`slim-trixie`) | `linux/amd64`, `linux/arm64` | Maintenance branch |

---

## What's Included

- **Runtime & Packaging:** Python `3.11`–`3.15`, `uv`, `uvx`, `pip`, `setuptools`, `wheel`.
- **Linting, Formatting & Typing:** `ruff`, `mypy`, `pyrefly`, `radon`.
- **Testing & Mutation:** `pytest`, `pytest-cov`, `pytest-asyncio`, `mutmut`, `pact-python`, `deepeval`.
- **Security, Migrations & Supply Chain:** `bandit`, `pip-audit`, `cyclonedx-py` (SBOM), `squawk` (PostgreSQL migration linter), `cosign` (artifact signing), `zizmor` (GitHub Actions security auditor).
- **OCR, PDF & System Utilities:** `tesseract-ocr`, `pytesseract`, `pillow`, `pypdf`, `git`, `curl`, `wget`, `zip`, `unzip`, `build-essential`.
- **Container Defaults:** `USER 10001:10001` (`appuser`, compatible with arbitrary `-u "$(id -u):$(id -g)"`), `WORKDIR /app`, `HOME=/tmp`, `UV_PYTHON_DOWNLOADS=never`, `UV_CACHE_DIR=/tmp/uv-cache`, telemetry disabled (`DEEPEVAL_TELEMETRY_OPT_OUT=YES`).

---

## Documentation, Source & Support

- **Full Standalone Guide, CI/CD & Compose Recipes:** [English](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/) · [Español](https://docs-11x.tecnoconsultores.net/es/qa-11x/docker-images/)
- **Docker Troubleshooting (UID/GID, caches & read-only tips):** [docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/](https://docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/)
- **Source Code, Dockerfile & Local Build Guide:** [github.com/tecno-consultores/base-pyhton-uv](https://github.com/tecno-consultores/base-pyhton-uv) *(historical repository slug)*
- **License:** [GPL-2.0-only](https://github.com/tecno-consultores/base-pyhton-uv/blob/main/LICENSE) — Copyright (C) 2026 Jesus Palencia (Tecno Consultores)
