

"""Async database helpers using asyncpg."""
from __future__ import annotations

from typing import Sequence

import asyncpg

from .config import settings

_pool: asyncpg.Pool | None = None


async def set_pool(pool: asyncpg.Pool | None = None) -> None:
    """Attach an existing pool or create one from settings."""
    global _pool
    if pool is not None:
        _pool = pool
        return
    _pool = await asyncpg.create_pool(dsn=settings.database_url)


async def close_pool() -> None:
    global _pool
    if _pool is not None:
        await _pool.close()
    _pool = None


def _require_pool() -> asyncpg.Pool:
    if _pool is None:
        raise RuntimeError("Database pool not initialized. Call set_pool() first.")
    return _pool


async def fetch_all(query: str, params: Sequence | None = None) -> list[dict]:
    pool = _require_pool()
    async with pool.acquire() as conn:
        rows = await conn.fetch(query, *(params or ()))
    return [dict(row) for row in rows]


async def fetch_one(query: str, params: Sequence | None = None) -> dict | None:
    pool = _require_pool()
    async with pool.acquire() as conn:
        row = await conn.fetchrow(query, *(params or ()))
    return dict(row) if row else None
