from fastapi import APIRouter
from pydantic import BaseModel, Field

from app.sentiment import predict, predict_batch

router = APIRouter(prefix="/sentiment", tags=["sentiment"])


class TextIn(BaseModel):
    text: str = Field(min_length=1, max_length=2000)


class BatchIn(BaseModel):
    texts: list[str] = Field(min_length=1, max_length=200)


class SentimentOut(BaseModel):
    label: str
    confidence: float
    scores: dict[str, float]


@router.post("", response_model=SentimentOut)
def sentiment(data: TextIn):
    return predict(data.text)


@router.post("/batch", response_model=list[SentimentOut])
def sentiment_batch(data: BatchIn):
    return predict_batch(data.texts)
