from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """服务端配置。

    模型默认走 DeepSeek 官方接口（OpenAI 兼容、单价低）。
    Key 只从环境变量或 .env 读取，不写进仓库，也不落库、不打日志。
    """

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: str = "sqlite:///./sift.db"

    # ---- 默认模型 ----
    model_base_url: str = "https://api.deepseek.com"
    model_name: str = "deepseek-chat"
    model_api_key: str = ""
    # 输出上限：一屏 10 条的结构化结果足够，卡住长回答省钱
    max_output_tokens: int = 1400
    request_timeout: float = 45.0
    # 429 / 5xx 的退避重试次数
    llm_max_retries: int = 2
    # 同一提示词结果的本地缓存时间（小时），重刷不重复计费
    llm_cache_ttl_hours: int = 6
    # 单次提示词里最多带多少个候选的关键词
    keyword_prompt_limit: int = 60

    # 探索内容比例，作为可调参数而非固定规则
    explore_ratio: float = 0.2
    # 单个信息流批次最多生成多少条
    digest_batch_size: int = 10
    # 一次提示词最多送入多少条候选
    candidate_limit: int = 40
    # 同一篇文章重复生成的冷却时间（小时）
    regenerate_cooldown_hours: int = 6


@lru_cache
def get_settings() -> Settings:
    return Settings()
