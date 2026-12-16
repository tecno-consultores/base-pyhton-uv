ARG PY_VERSION=3.15
ARG BASE_RUNTIME_DISTRO=slim-trixie
ARG UV_VERSION=latest
ARG RUFF_VERSION=latest
ARG SQUAWK_VERSION=2.75.0
ARG SQUAWK_SHA256_AMD64=52aca7f94616f2fee276d6815ed96d34f307e74227166a20ff3f7318d56369ca
ARG SQUAWK_SHA256_ARM64=a41d3d0d4ef76ff2408e03723c90bdd2ee413f51f1103fc0ec2c1f59eee632c0
ARG COSIGN_VERSION=3.1.6
ARG COSIGN_X_NET_PATCH=v0.64.0
ARG COSIGN_KLAUSPOST_PATCH=v1.20.2
ARG ZIZMOR_VERSION=1.33.1
ARG ZIZMOR_SHA256_AMD64=3e6a301c7a820a2501915f5a9de8c0486da82bdec7965f068477538a98743d43
ARG ZIZMOR_SHA256_ARM64=aa487c792a7cbbe86e4f8dccd3b66de33b3b51813c090aaa0842d7ea08a3fc35

FROM ghcr.io/astral-sh/uv:${UV_VERSION} AS uv-bin
FROM ghcr.io/astral-sh/ruff:${RUFF_VERSION} AS ruff-bin

FROM --platform=$BUILDPLATFORM golang:1-alpine AS cosign-builder
ARG TARGETARCH
ARG COSIGN_VERSION
ARG COSIGN_X_NET_PATCH
ARG COSIGN_KLAUSPOST_PATCH

RUN apk add --no-cache git ca-certificates \
    && git clone --depth 1 --branch "v${COSIGN_VERSION}" https://github.com/sigstore/cosign.git /src-cosign \
    && cd /src-cosign \
    && go get "golang.org/x/net@${COSIGN_X_NET_PATCH}" "github.com/klauspost/compress@${COSIGN_KLAUSPOST_PATCH}" \
    && go mod tidy \
    && CGO_ENABLED=0 GOOS=linux GOARCH="${TARGETARCH}" \
         go build -trimpath -ldflags="-s -w -X sigs.k8s.io/release-utils/version.gitVersion=v${COSIGN_VERSION}" \
         -o /out/cosign ./cmd/cosign \
    && go version -m /out/cosign | grep -Eq "GOARCH=${TARGETARCH}$" \
    && rm -rf /src-cosign

FROM --platform=$BUILDPLATFORM debian:trixie-slim AS security-tools
ARG TARGETARCH
ARG SQUAWK_VERSION
ARG SQUAWK_SHA256_AMD64
ARG SQUAWK_SHA256_ARM64
ARG ZIZMOR_VERSION
ARG ZIZMOR_SHA256_AMD64
ARG ZIZMOR_SHA256_ARM64

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN export DEBIAN_FRONTEND=noninteractive \
    && apt-get update -qq \
    && apt-get install -y --no-install-recommends ca-certificates curl tar \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /out /tmp/dl \
    && case "${TARGETARCH}" in \
         amd64) \
           SQUAWK_ASSET="squawk-linux-musl-x64"; SQUAWK_SHA="${SQUAWK_SHA256_AMD64}"; \
           ZIZMOR_ASSET="zizmor-x86_64-unknown-linux-gnu.tar.gz"; ZIZMOR_SHA="${ZIZMOR_SHA256_AMD64}"; \
           ;; \
         arm64) \
           SQUAWK_ASSET="squawk-linux-musl-arm64"; SQUAWK_SHA="${SQUAWK_SHA256_ARM64}"; \
           ZIZMOR_ASSET="zizmor-aarch64-unknown-linux-gnu.tar.gz"; ZIZMOR_SHA="${ZIZMOR_SHA256_ARM64}"; \
           ;; \
         *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
       esac \
    && curl -fsSL --retry 5 --retry-delay 2 \
         "https://github.com/sbdchd/squawk/releases/download/v${SQUAWK_VERSION}/${SQUAWK_ASSET}" \
         -o /tmp/dl/squawk \
    && echo "${SQUAWK_SHA}  /tmp/dl/squawk" | sha256sum -c - \
    && install -m 0755 /tmp/dl/squawk /out/squawk \
    && curl -fsSL --retry 5 --retry-delay 2 \
         "https://github.com/zizmorcore/zizmor/releases/download/v${ZIZMOR_VERSION}/${ZIZMOR_ASSET}" \
         -o /tmp/dl/zizmor.tar.gz \
    && echo "${ZIZMOR_SHA}  /tmp/dl/zizmor.tar.gz" | sha256sum -c - \
    && tar -xzf /tmp/dl/zizmor.tar.gz -C /tmp/dl \
    && ZIZMOR_BIN="$(find /tmp/dl -maxdepth 3 -type f -name zizmor | head -n 1)" \
    && test -n "${ZIZMOR_BIN}" \
    && install -m 0755 "${ZIZMOR_BIN}" /out/zizmor \
    && rm -rf /tmp/dl

FROM python:${PY_VERSION}-${BASE_RUNTIME_DISTRO}

ARG PY_VERSION
ARG TARGETARCH

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

COPY --from=uv-bin /uv /uvx /usr/local/bin/
COPY --from=ruff-bin /ruff /usr/local/bin/
COPY --from=cosign-builder --chmod=0755 /out/cosign /usr/local/bin/cosign
COPY --from=security-tools --chmod=0755 /out/squawk /out/zizmor /usr/local/bin/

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
      org.opencontainers.image.description="Base Python ${PY_VERSION} QA-11X v2 image with uv, ruff, mypy, pyrefly, cyclonedx-py, squawk, cosign, zizmor, AI evals, Pact, pip-audit and OCR" \
      org.opencontainers.image.source="https://github.com/tecno-consultores/base-pyhton-uv" \
      org.opencontainers.image.url="https://hub.docker.com/r/sinfallas/base-python-uv" \
      org.opencontainers.image.licenses="GPL-2.0-only" \
      org.opencontainers.image.version="${PY_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}"

USER 10001:10001
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD python3 --version >/dev/null && uv --version >/dev/null && ruff --version >/dev/null && pyrefly --version >/dev/null && cyclonedx-py --version >/dev/null && pytest --version >/dev/null && squawk --version >/dev/null && cosign version >/dev/null && zizmor --version >/dev/null || exit 1
CMD ["/bin/bash"]
