"""OpenAI 兼容模型调用。

API Key 只在单次请求的内存中使用，不落库、不写日志（产品文档 4.2）。
"""

from __future__ import annotations

import time
from dataclasses import dataclass

import httpx


class LLMError(RuntimeError):
    """可直接展示给用户的模型调用错误。"""


@dataclass(slots=True)
class ModelConfig:
    base_url: str
    api_key: str
    model: str
    timeout: float = 60.0


def _chat_endpoint(base_url: str) -> str:
    base = base_url.rstrip("/")
    if base.endswith("/chat/completions"):
        return base
    return f"{base}/chat/completions"


async def chat(
    config: ModelConfig,
    messages: list[dict],
    temperature: float = 0.3,
    json_mode: bool = False,
) -> str:
    payload: dict = {
        "model": config.model,
        "messages": messages,
        "temperature": temperature,
    }
    if json_mode:
        payload["response_format"] = {"type": "json_object"}

    headers = {
        "Authorization": f"Bearer {config.api_key}",
        "Content-Type": "application/json",
    }

    try:
        async with httpx.AsyncClient(timeout=config.timeout) as client:
            resp = await client.post(_chat_endpoint(config.base_url), json=payload, headers=headers)
    except httpx.TimeoutException as exc:
        raise LLMError("模型服务超时，请稍后重试") from exc
    except httpx.HTTPError as exc:
        raise LLMError(f"无法连接模型服务：{exc}") from exc

    if resp.status_code == 401:
        raise LLMError("API Key 无效或已过期")
    if resp.status_code == 404:
        raise LLMError("接口地址或模型名称不存在，请检查 Base URL 与 Model")
    if resp.status_code == 429:
        raise LLMError("模型服务限流，请稍后重试")
    if resp.status_code >= 400:
        raise LLMError(f"模型服务返回 {resp.status_code}：{resp.text[:200]}")

    try:
        data = resp.json()
        content = data["choices"][0]["message"]["content"]
    except (ValueError, KeyError, IndexError) as exc:
        raise LLMError("模型返回格式不符合 OpenAI 兼容协议") from exc

    if not content:
        raise LLMError("模型返回为空")
    return content


async def test_connection(config: ModelConfig) -> tuple[bool, int | None, str]:
    started = time.perf_counter()
    try:
        await chat(
            config,
            [
                {"role": "system", "content": "你是连通性测试助手。"},
                {"role": "user", "content": "只回复两个字：可用"},
            ],
            temperature=0,
        )
    except LLMError as exc:
        return False, None, str(exc)
    latency = int((time.perf_counter() - started) * 1000)
    return True, latency, "接口可用"
