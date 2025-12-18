"""Pydantic models for FastAPI responses."""
from __future__ import annotations

from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class HealthResponse(BaseModel):
    status: str = Field(example="ok")
    database_connected: bool = Field(example=True)


class UserSubscription(BaseModel):
    user_id: int
    email: str
    username: str
    subscription_id: Optional[int] = None
    status: Optional[str] = None
    plan_name: Optional[str] = None
    price: Optional[float] = None
    current_period_end: Optional[datetime] = None


class SubscriptionSummary(BaseModel):
    plan_name: str
    active_count: int
    cancelled_count: int
    monthly_revenue: float | None


class MonitoringStats(BaseModel):
    foreign_table_schema: str
    foreign_table_name: str
    foreign_server_name: str
