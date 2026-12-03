from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .api import articles, feed, feedback, models_test, profile, sources
from .db import Base, engine


@asynccontextmanager
async def lifespan(app: FastAPI):
    Base.metadata.create_all(bind=engine)
    yield


app = FastAPI(title="Sift API", version="0.2.0", lifespan=lifespan)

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
app.include_router(sources.router)
app.include_router(models_test.router)


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "service": "sift-api"}
