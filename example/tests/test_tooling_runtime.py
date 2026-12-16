"""Runtime tests for OCR, PDF, AI evals, Pact, uv, and pip-audit."""

from __future__ import annotations

import importlib
import subprocess
import sys

import pytest

from qa_smoke.ocr_pdf import pdf_roundtrip_pages, render_and_ocr_token


def test_ocr_and_pdf_roundtrip() -> None:
    extracted = render_and_ocr_token("QA11X")
    assert isinstance(extracted, str)
    assert pdf_roundtrip_pages(2) == 2
    with pytest.raises(ValueError, match="positive"):
        pdf_roundtrip_pages(0)


def test_preinstalled_tooling_imports_and_cli() -> None:
    uv_res = subprocess.run(
        ["uv", "--version"],
        check=True,
        capture_output=True,
        text=True,
    )
    assert "uv " in uv_res.stdout
    audit_res = subprocess.run(
        ["pip-audit", "--version"],
        check=True,
        capture_output=True,
        text=True,
    )
    assert "pip-audit" in audit_res.stdout
    pyrefly_res = subprocess.run(
        ["pyrefly", "--version"],
        check=True,
        capture_output=True,
        text=True,
    )
    assert "pyrefly" in pyrefly_res.stdout.lower()
    cdx_res = subprocess.run(
        ["cyclonedx-py", "--version"],
        check=True,
        capture_output=True,
        text=True,
    )
    assert cdx_res.stdout.strip() != ""
    squawk_res = subprocess.run(
        ["squawk", "--version"],
        check=True,
        capture_output=True,
        text=True,
    )
    assert "squawk" in squawk_res.stdout.lower()
    cosign_res = subprocess.run(
        ["cosign", "version"],
        check=True,
        capture_output=True,
        text=True,
    )
    assert cosign_res.stdout.strip() != ""
    zizmor_res = subprocess.run(
        ["zizmor", "--version"],
        check=True,
        capture_output=True,
        text=True,
    )
    assert "zizmor" in zizmor_res.stdout.lower()
    if sys.version_info < (3, 16):
        assert importlib.import_module("deepeval") is not None
        assert importlib.import_module("pact") is not None
