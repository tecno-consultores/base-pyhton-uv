"""Deterministic arithmetic and async helpers for QA-11X verification."""

from __future__ import annotations

import asyncio


def apply_discount(amount_cents: int, percent: int) -> int:
    """Return discounted amount in integer cents."""
    if amount_cents < 0:
        raise ValueError("amount_cents must be non-negative")
    if percent < 0 or percent > 100:
        raise ValueError("percent must be between 0 and 100")
    return (amount_cents * (100 - percent)) // 100


async def async_total(values: list[int]) -> int:
    """Compute sum asynchronously to verify pytest-asyncio runtime."""
    await asyncio.sleep(0)
    return sum(values)
