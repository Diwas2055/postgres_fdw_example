"""Application settings for the FastAPI service."""
from __future__ import annotations

import os
from dataclasses import dataclass

from dotenv import load_dotenv

load_dotenv()


@dataclass(slots=True)
class Settings:
    database_url: str = os.getenv(
        "DATABASE_URL",
        "postgresql://webapi_admin:webapi_secure_pass@localhost:5432/webapi_db",
    )
    app_name: str = "postgres_fdw_example_api"


settings = Settings()
