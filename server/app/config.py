from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """服务端配置。模型 Key 不落库，由客户端按请求透传。"""

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: str = "sqlite:///./sift.db"

    # 探索内容比例，作为可调参数而非固定规则
    explore_ratio: float = 0.2
    # 单个信息流批次最多生成多少条
    digest_batch_size: int = 10
    # 一次提示词最多送入多少条候选
    candidate_limit: int = 40
    # 同一篇文章重复生成的冷却时间（小时）
    regenerate_cooldown_hours: int = 6

    request_timeout: float = 60.0


@lru_cache
def get_settings() -> Settings:
    return Settings()
