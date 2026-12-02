"""Unit tests for qa_smoke.calculator (100% line & branch coverage)."""

from __future__ import annotations

import pytest

from qa_smoke.calculator import apply_discount, async_total


def test_apply_discount_nominal_and_boundaries() -> None:
    assert apply_discount(1000, 0) == 1000
    assert apply_discount(1000, 15) == 850
    assert apply_discount(1000, 100) == 0
    assert apply_discount(0, 50) == 0


def test_apply_discount_rejects_invalid_inputs() -> None:
    with pytest.raises(ValueError, match="non-negative"):
        apply_discount(-1, 10)
    with pytest.raises(ValueError, match="between 0 and 100"):
        apply_discount(100, -1)
    with pytest.raises(ValueError, match="between 0 and 100"):
        apply_discount(100, 101)


@pytest.mark.asyncio
async def test_async_total() -> None:
    assert await async_total([10, 20, 12]) == 42
    assert await async_total([]) == 0
