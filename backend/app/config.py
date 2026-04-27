"""
Application configuration via environment variables.
"""

from pydantic_settings import BaseSettings
from typing import List


class Settings(BaseSettings):
    # Database
    database_host: str = "127.0.0.1"
    database_port: int = 5432
    database_name: str = "foodloop"
    database_user: str = "foodloop_app"
    database_password: str = "changeme_in_production"

    # Server
    api_host: str = "0.0.0.0"
    api_port: int = 8000
    cors_origins: str = "http://localhost:4200,http://localhost:3000"

    # ML Clustering thresholds
    cluster_radius_km: float = 3.0
    cluster_min_servings: int = 50

    @property
    def cors_origin_list(self) -> List[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def dsn(self) -> str:
        return (
            f"postgresql://{self.database_user}:{self.database_password}"
            f"@{self.database_host}:{self.database_port}/{self.database_name}"
        )

    class Config:
        env_file = ".env"
        env_file_encoding = "utf-8"


settings = Settings()
