"""FastAPI entrypoint exposing subscription insights via postgres_fdw."""
from __future__ import annotations

from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException

from . import schemas
from .database import close_pool, fetch_all, fetch_one, set_pool


@asynccontextmanager
async def lifespan(app: FastAPI):
    await set_pool()
    try:
        yield
    finally:
        await close_pool()


app = FastAPI(title="postgres_fdw_example_api", lifespan=lifespan)


@app.get("/health", response_model=schemas.HealthResponse)
async def health_check() -> schemas.HealthResponse:
    try:
        await fetch_one("SELECT 1 AS ok")
        return schemas.HealthResponse(status="ok", database_connected=True)
    except Exception as exc:  # pragma: no cover - simple demo handling
        raise HTTPException(status_code=503, detail=f"database error: {exc}") from exc


@app.get("/users/{user_id}/subscription", response_model=schemas.UserSubscription)
async def user_subscription(user_id: int) -> schemas.UserSubscription:
    row = await fetch_one(
        """
        SELECT
            u.user_id,
            u.email,
            u.username,
            s.subscription_id,
            s.status,
            p.plan_name,
            p.price,
            s.current_period_end
        FROM users u
        LEFT JOIN sub_data.subscriptions s ON u.user_id = s.user_id
        LEFT JOIN sub_data.plans p ON s.plan_id = p.plan_id
        WHERE u.user_id = %s
        """,
        (user_id,)
    )
    if not row:
        raise HTTPException(status_code=404, detail="user not found")
    return schemas.UserSubscription(**row)


@app.get("/subscriptions/summary", response_model=list[schemas.SubscriptionSummary])
async def subscription_summary() -> list[schemas.SubscriptionSummary]:
    rows = await fetch_all(
        """
        SELECT plan_name, active_count, cancelled_count, monthly_revenue
        FROM subscription_summary
        ORDER BY monthly_revenue DESC NULLS LAST
        """
    )
    return [schemas.SubscriptionSummary(**row) for row in rows]


@app.get("/monitoring/foreign-tables", response_model=list[schemas.MonitoringStats])
async def monitoring_foreign_tables() -> list[schemas.MonitoringStats]:
    rows = await fetch_all(
        """
        SELECT 
            foreign_table_schema,
            foreign_table_name,
            foreign_server_name
        FROM information_schema.foreign_tables
        WHERE foreign_table_schema = 'sub_data'
        ORDER BY foreign_table_name
        """
    )
    return [schemas.MonitoringStats(**row) for row in rows]
