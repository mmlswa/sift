"""OpenAI 兼容模型调用。

API Key 只在单次请求的内存中使用，不落库、不写日志（产品文档 4.2）。

成本控制做在三处：
1. 输出上限 max_tokens，结构化结果用不到长文本；
2. 静态提示词在前、动态候选在后，命中 DeepSeek 的 prompt 缓存；
3. 同输入结果本地缓存（默认 6 小时），重刷、多端共用不重复计费。
"""

from __future__ import annotations

import asyncio
import hashlib
import json
import time
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

import httpx

from ..config import get_settings

CACHE_DIR = Path(__file__).resolve().parents[2] / ".cache" / "llm"
USAGE_FILE = Path(__file__).resolve().parents[2] / ".cache" / "usage.json"

settings = get_settings()


class LLMError(RuntimeError):
    """可直接展示给用户的模型调用错误。"""


@dataclass(slots=True)
class ModelConfig:
    base_url: str
    api_key: str
    model: str
    timeout: float = 45.0
    max_tokens: int = 1400


@dataclass(slots=True)
class ChatResult:
    text: str
    prompt_tokens: int = 0
    completion_tokens: int = 0
    cache_hit: bool = False
    served_from_local_cache: bool = False


def default_model_config() -> ModelConfig | None:
    """内置默认模型；没配 Key 时返回 None，由调用方决定怎么提示。"""

    if not settings.model_api_key:
        return None
    return ModelConfig(
        base_url=settings.model_base_url,
        api_key=settings.model_api_key,
        model=settings.model_name,
        timeout=settings.request_timeout,
        max_tokens=settings.max_output_tokens,
    )


def _chat_endpoint(base_url: str) -> str:
    base = base_url.rstrip("/")
    if base.endswith("/chat/completions"):
        return base
    return f"{base}/chat/completions"


def _cache_key(config: ModelConfig, messages: list[dict], temperature: float) -> str:
    blob = json.dumps(
        {"model": config.model, "messages": messages, "temperature": temperature},
        ensure_ascii=False,
        sort_keys=True,
    )
    return hashlib.sha256(blob.encode("utf-8")).hexdigest()


def _read_cache(key: str) -> str | None:
    if settings.llm_cache_ttl_hours <= 0:
        return None
    path = CACHE_DIR / f"{key}.json"
    if not path.exists():
        return None
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    created = datetime.fromisoformat(payload["created_at"])
    age_hours = (datetime.now(timezone.utc) - created).total_seconds() / 3600
    if age_hours > settings.llm_cache_ttl_hours:
        return None
    return payload.get("text")


def _write_cache(key: str, text: str) -> None:
    if settings.llm_cache_ttl_hours <= 0:
        return
    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        (CACHE_DIR / f"{key}.json").write_text(
            json.dumps(
                {"text": text, "created_at": datetime.now(timezone.utc).isoformat()},
                ensure_ascii=False,
            ),
            encoding="utf-8",
        )
    except OSError:
        pass


def record_usage(result: ChatResult) -> None:
    """只累计 token 数，用来估成本；不含任何请求内容。"""

    if result.served_from_local_cache or not (result.prompt_tokens or result.completion_tokens):
        return
    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    try:
        data = json.loads(USAGE_FILE.read_text(encoding="utf-8")) if USAGE_FILE.exists() else {}
    except (OSError, ValueError):
        data = {}
    bucket = data.setdefault(today, {"calls": 0, "prompt_tokens": 0, "completion_tokens": 0})
    bucket["calls"] += 1
    bucket["prompt_tokens"] += result.prompt_tokens
    bucket["completion_tokens"] += result.completion_tokens
    try:
        USAGE_FILE.parent.mkdir(parents=True, exist_ok=True)
        USAGE_FILE.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    except OSError:
        pass


async def _post(config: ModelConfig, payload: dict) -> dict:
    headers = {
        "Authorization": f"Bearer {config.api_key}",
        "Content-Type": "application/json",
    }
    attempts = settings.llm_max_retries + 1
    last_error: Exception | None = None
    for attempt in range(attempts):
        try:
            async with httpx.AsyncClient(timeout=config.timeout) as client:
                resp = await client.post(_chat_endpoint(config.base_url), json=payload, headers=headers)
        except httpx.TimeoutException as exc:
            last_error = exc
            await asyncio.sleep(1.5 * (attempt + 1))
            continue
        except httpx.HTTPError as exc:
            raise LLMError(f"无法连接模型服务：{exc}") from exc

        if resp.status_code == 401:
            raise LLMError("API Key 无效或已过期")
        if resp.status_code == 404:
            raise LLMError("接口地址或模型名称不存在，请检查 Base URL 与 Model")
        if resp.status_code in (429, 500, 502, 503, 504) and attempt + 1 < attempts:
            last_error = LLMError(f"模型服务返回 {resp.status_code}")
            await asyncio.sleep(1.5 * (attempt + 1))
            continue
        if resp.status_code == 429:
            raise LLMError("模型服务限流，请稍后重试")
        if resp.status_code >= 400:
            raise LLMError(f"模型服务返回 {resp.status_code}：{resp.text[:200]}")

        try:
            return resp.json()
        except ValueError as exc:
            raise LLMError("模型返回不是合法 JSON") from exc

    raise LLMError(f"模型服务暂时不可用：{last_error}") from last_error


async def chat_ex(
    config: ModelConfig,
    messages: list[dict],
    temperature: float = 0.3,
    json_mode: bool = False,
    *,
    use_cache: bool = True,
) -> ChatResult:
    key = _cache_key(config, messages, temperature)
    if use_cache:
        cached = _read_cache(key)
        if cached is not None:
            return ChatResult(text=cached, served_from_local_cache=True)

    payload: dict = {
        "model": config.model,
        "messages": messages,
        "temperature": temperature,
        "max_tokens": config.max_tokens,
    }
    if json_mode:
        payload["response_format"] = {"type": "json_object"}

    data = await _post(config, payload)
    try:
        content = data["choices"][0]["message"]["content"]
    except (KeyError, IndexError) as exc:
        raise LLMError("模型返回格式不符合 OpenAI 兼容协议") from exc
    if not content:
        raise LLMError("模型返回为空")

    usage = data.get("usage") or {}
    result = ChatResult(
        text=content,
        prompt_tokens=int(usage.get("prompt_tokens") or 0),
        completion_tokens=int(usage.get("completion_tokens") or 0),
        cache_hit=bool(usage.get("prompt_cache_hit_tokens")),
    )
    if use_cache:
        _write_cache(key, content)
    record_usage(result)
    return result


async def chat(
    config: ModelConfig,
    messages: list[dict],
    temperature: float = 0.3,
    json_mode: bool = False,
) -> str:
    result = await chat_ex(config, messages, temperature, json_mode)
    return result.text


async def test_connection(config: ModelConfig) -> tuple[bool, int | None, str]:
    started = time.perf_counter()
    try:
        await chat_ex(
            config,
            [
                {"role": "system", "content": "你是连通性测试助手。"},
                {"role": "user", "content": "只回复两个字：可用"},
            ],
            temperature=0,
            use_cache=False,
        )
    except LLMError as exc:
        return False, None, str(exc)
    latency = int((time.perf_counter() - started) * 1000)
    return True, latency, "接口可用"
