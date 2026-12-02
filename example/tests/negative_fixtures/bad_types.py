"""Deliberately mistyped fixture for mypy --strict negative verification (must fail)."""


def broken_add(a: int, b: int) -> int:
    return a + "not-an-int" + b
