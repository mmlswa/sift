from fastapi import APIRouter

from ..schemas import ModelTestIn, ModelTestOut
from ..services.llm import ModelConfig, test_connection

router = APIRouter(prefix="/api/models", tags=["models"])


@router.post("/test", response_model=ModelTestOut)
async def test_model(payload: ModelTestIn) -> ModelTestOut:
    """接口测试：真正发一次最小请求，区分 Key 错误、超时、地址错误。"""

    ok, latency_ms, message = await test_connection(
        ModelConfig(base_url=payload.base_url, api_key=payload.api_key, model=payload.model)
    )
    return ModelTestOut(ok=ok, latency_ms=latency_ms, message=message)
