from fastapi import Header, HTTPException

from ..services.llm import ModelConfig


async def model_config(
    x_sift_base_url: str = Header(default="https://api.openai.com/v1"),
    x_sift_model_key: str = Header(default=""),
    x_sift_model: str = Header(default="gpt-4o-mini"),
) -> ModelConfig:
    """模型配置由客户端随请求携带，服务端不持久化、不写日志。"""

    if not x_sift_model_key:
        raise HTTPException(
            status_code=401,
            detail={"code": "missing_model_key", "message": "缺少模型 API Key，请先在应用内完成配置"},
        )
    return ModelConfig(base_url=x_sift_base_url, api_key=x_sift_model_key, model=x_sift_model)
