ARG PY_VERSION=3.15
ARG BASE_RUNTIME_DISTRO=slim-trixie
ARG UV_VERSION=latest
ARG RUFF_VERSION=latest

FROM ghcr.io/astral-sh/uv:${UV_VERSION} AS uv-bin
FROM ghcr.io/astral-sh/ruff:${RUFF_VERSION} AS ruff-bin

FROM python:${PY_VERSION}-${BASE_RUNTIME_DISTRO}

ARG PY_VERSION
ARG TARGETARCH

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

COPY --from=uv-bin /uv /uvx /usr/local/bin/
COPY --from=ruff-bin /ruff /usr/local/bin/

ENV HOME=/tmp \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PYTHON_DOWNLOADS=never \
    UV_PYTHON=python${PY_VERSION} \
    UV_CACHE_DIR=/tmp/uv-cache \
    DEEPEVAL_TELEMETRY_OPT_OUT=YES

WORKDIR /app

RUN --mount=type=cache,id=apt-cache-${TARGETARCH},target=/var/cache/apt,sharing=locked \
    --mount=type=cache,id=apt-lists-${TARGETARCH},target=/var/lib/apt/lists,sharing=locked \
    if [ -f /etc/apt/apt.conf.d/docker-clean ]; then mv /etc/apt/apt.conf.d/docker-clean /tmp/docker-clean; fi \
    && export DEBIAN_FRONTEND=noninteractive \
    && apt-get update -qq \
    && apt-get -y dist-upgrade \
    && apt-get -y install --no-install-recommends --no-install-suggests \
        gnupg build-essential gettext ca-certificates curl git zip unzip wget nano tesseract-ocr \
    && apt-get -y autoremove --purge \
    && if [ -f /tmp/docker-clean ]; then mv /tmp/docker-clean /etc/apt/apt.conf.d/docker-clean; fi \
    && rm -rf /tmp/*

RUN --mount=type=cache,id=uv-cache-${TARGETARCH},target=/root/.cache/uv,sharing=locked \
    groupadd -g 10001 appgroup \
    && useradd -u 10001 -g appgroup -m -d /home/appuser -s /usr/sbin/nologin appuser \
    && UV_CACHE_DIR=/root/.cache/uv \
       UV_HTTP_TIMEOUT=120 \
       UV_HTTP_RETRIES=5 \
       UV_CONCURRENT_DOWNLOADS=8 \
       uv pip install --system --upgrade \
        "pip>=26.3" \
        "setuptools>=82" \
        "wheel" \
        "dependency-groups" \
        "distlib" \
        "pyproject-hooks" \
        "resolvelib" \
        "pytest" \
        "pytest-cov" \
        "pytest-asyncio" \
        "mypy" \
        "pyrefly" \
        "bandit" \
        "radon" \
        "mutmut" \
        "pip-audit" \
        "cyclonedx-bom" \
        "deepeval>=4.0; python_version < '3.16'" \
        "pact-python; python_version < '3.16'" \
        "pypdf" \
        "pillow" \
        "pytesseract" \
    && rm -rf /usr/local/lib/python*/ensurepip/_bundled \
    && SITE_PKG="$(python3 -c 'import site; print(site.getsitepackages()[0])')" \
    && find "${SITE_PKG}/pip/_vendor" -mindepth 1 ! -name '__init__.py' -exec rm -rf {} + \
    && sed -i 's/^DEBUNDLED = False$/DEBUNDLED = True/' "${SITE_PKG}/pip/_vendor/__init__.py" \
    && if [ -f "${SITE_PKG}/mutmut/__main__.py" ]; then \
         sed -i 's/item\._nodeid/item.nodeid/g' "${SITE_PKG}/mutmut/__main__.py"; \
         python3 -m compileall -q "${SITE_PKG}/mutmut"; \
       fi \
    && python3 -m compileall -q "${SITE_PKG}/pip/_vendor" \
    && chmod -R a+rX /usr/local/bin /usr/local/lib/python* \
    && chown -R 10001:10001 /app /home/appuser \
    && rm -rf /tmp/*

ARG BUILD_DATE=""
LABEL org.opencontainers.image.title="sinfallas/base-python-uv" \
      org.opencontainers.image.authors="Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)" \
      org.opencontainers.image.description="Base Python ${PY_VERSION} QA-11X v2 image with uv, ruff, mypy, pyrefly, cyclonedx-py, AI evals, Pact, pip-audit and OCR" \
      org.opencontainers.image.source="https://github.com/tecno-consultores/base-pyhton-uv" \
      org.opencontainers.image.url="https://hub.docker.com/r/sinfallas/base-python-uv" \
      org.opencontainers.image.licenses="GPL-2.0-only" \
      org.opencontainers.image.version="${PY_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}"

USER 10001:10001
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD python3 --version >/dev/null && uv --version >/dev/null && ruff --version >/dev/null && pyrefly --version >/dev/null && cyclonedx-py --version >/dev/null && pytest --version >/dev/null || exit 1
CMD ["/bin/bash"]
