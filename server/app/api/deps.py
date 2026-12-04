from fastapi import Header, HTTPException

from ..services import llm
from ..services.llm import ModelConfig


async def model_config(
    x_sift_base_url: str = Header(default=""),
    x_sift_model_key: str = Header(default=""),
    x_sift_model: str = Header(default=""),
) -> ModelConfig:
    """模型配置：客户端带了自己的就用客户端的，没带就回落到服务端默认。

    默认 Key 来自环境变量 / .env，不进代码仓库，也不回传给客户端。
    """

    if x_sift_model_key:
        return ModelConfig(
            base_url=x_sift_base_url or "https://api.deepseek.com",
            api_key=x_sift_model_key,
            model=x_sift_model or "deepseek-chat",
        )

    fallback = llm.default_model_config()
    if fallback is None:
        raise HTTPException(
            status_code=401,
            detail={"code": "missing_model_key", "message": "服务端未配置默认模型，请先在应用内填写 API Key"},
        )
    return fallback
