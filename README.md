# base-python-uv

[![Descargas de Docker](https://img.shields.io/docker/pulls/sinfallas/base-python-uv?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/base-python-uv)

A multi-architecture (`linux/amd64`, `linux/arm64`) non-root (`10001:10001`) Python (Debian `slim-trixie`) Docker image with `uv`, `ruff`, QA tooling, AI evals, Pact, `pip-audit`, and OCR. The tag corresponds to the Python version (`3.11`, `3.12`, `3.13`, `3.14`, `3.15`, and `latest` -> `3.15`).

## Installed OS packages

* `gnupg`
* `build-essential`
* `gettext`
* `ca-certificates`
* `curl`
* `git`
* `zip`
* `unzip`
* `wget`
* `nano`
* `tesseract-ocr`

## Installed CLI & Python packages

* `uv` / `uvx` (`ghcr.io/astral-sh/uv`)
* `ruff` (`ghcr.io/astral-sh/ruff`)
* `pip`, `setuptools`, `wheel`, `dependency-groups`, `distlib`, `pyproject-hooks`, `resolvelib`
* `pytest`, `pytest-cov`, `pytest-asyncio`
* `mypy`, `bandit`, `radon`, `mutmut`, `pip-audit`
* `deepeval`, `pact-python`
* `pypdf`, `pillow`, `pytesseract`

## Parallel build with Docker Buildx Bake (`docker-bake.hcl`)

All supported Python versions are built from a single parameterized `Dockerfile` orchestrated by `docker-bake.hcl` (default concurrency: **3 simultaneous target builds**):

```bash
# Build and push all Python versions (3.11..3.15 + latest) with 3 parallel jobs
./build.sh

# Build and push a single target
./build.sh python-3-15

# Build and load locally for the host architecture (no push)
./build.sh --local python-3-15

# Preview resolved Bake plan or run static Dockerfile/BuildKit checks
./build.sh --print
./build.sh --check

# Override concurrency or tool versions
BAKE_JOBS=2 UV_VERSION=latest RUFF_VERSION=latest ./build.sh
```

Direct `docker buildx bake` usage is also supported:

```bash
docker buildx bake --jobs 3 --push
```

## Get this image on

* https://hub.docker.com/r/sinfallas/base-python-uv

Copyright (C) 2026 Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)
