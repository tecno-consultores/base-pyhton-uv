# Changelog

All notable changes to `sinfallas/base-python-uv` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.0] - 2026-12-31

### Added
- Added standalone Docker Hub overview (`DOCKERHUB.md`).

### Security
- Rebuilt full multi-architecture matrix (`3.11`, `3.12`, `3.13`, `3.14`, `3.15`, `latest`) with updated Debian Trixie security packages (`linux-libc-dev >= 6.12.123-1`, resolving 48 `HIGH`/`CRITICAL` kernel header CVEs).

### Changed
- Bumped SHA-256 verified `squawk` `v2.75.0` → `v2.77.0` (`amd64`/`arm64`) and `cosign` `v3.1.6` → `v3.1.7` (with `golang.org/x/net@v0.65.0` and `github.com/klauspost/compress@v1.21.0`) in `Dockerfile` and `llms.txt`.

## [2026-12-18]

### Changed
- Rebuilt full multi-architecture matrix (`3.11`, `3.12`, `3.13`, `3.14`, `3.15`, `latest`) bringing Wave 5 security binaries (`squawk`, `cosign`, `zizmor`) plus updated `uv` (`0.14.0`) and `ruff` (`0.17.8`) to all Python tags.
- Migrated legacy `changelog` to Keep a Changelog format (`CHANGELOG.md`).

## [2026-12-16]

### Added
- Bundled Wave 5 security tools: SHA-256 verified `squawk` (`v2.75.0`), CVE-patched `cosign` (`v3.1.6`), and SHA-256 verified `zizmor` (`v1.33.1`).
- Added `README.es.md`, `llms.txt` (`<= 4 KB`), and offline trimodal virgin/nominal/degraded lab validation in `build.sh`.

## [2026-12-09]

### Fixed
- Locked `uv` BuildKit cache, bounded download retries/timeouts, and hardened offline Trivy flags in `build.sh`.

## [2026-12-02]

### Added
- Added `example/` QA suite, `mutmut` pytest-9 compatibility patch, `validate`/`release` Bake targets, Trivy `0.76.2` gate, and updated `README.md`.

## [2026-12-01]

### Changed
- Unified Python `3.11`–`3.15` Dockerfiles into a single parameterized `Dockerfile` + `docker-bake.hcl`.

## [2026-11-13]

### Added
- Preinstalled QA-11X v2 Python tooling (`deepeval`, `pact-python`, `pip-audit`, `pyrefly`, `mypy`, `bandit`, `radon`, `mutmut`, `cyclonedx-bom`, and OCR/PDF tools `tesseract-ocr`, `pillow`, `pytesseract`, `pypdf`) with `pip/_vendor` debundling and `ensurepip/_bundled` removal.

## [2024-12-19]

### Added
- Initial release of `sinfallas/base-python-uv`.
