from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .api import articles, feed, feedback, keywords, models_test, profile, sources
from .db import ensure_schema


@asynccontextmanager
async def lifespan(app: FastAPI):
    ensure_schema()
    yield


app = FastAPI(title="Sift API", version="0.1.0", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(articles.router)
app.include_router(feed.router)
app.include_router(feedback.router)
app.include_router(profile.router)
app.include_router(keywords.router)
app.include_router(sources.router)
app.include_router(models_test.router)


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "service": "sift-api"}
