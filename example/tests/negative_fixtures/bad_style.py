"""Deliberately unlinted fixture for Ruff negative verification (must fail)."""

import os, sys  # noqa: E401


def unused_var() -> int:
    unused = 123
    return 1
