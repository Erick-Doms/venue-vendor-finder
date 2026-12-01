"""
Sentiment prediction gamit ang fine-tuned model (models/sentiment_finetuned).
Ang model ma-load ra kausa, dayon i-reuse.
"""
from pathlib import Path

import torch
from transformers import AutoModelForSequenceClassification, AutoTokenizer

MODEL_DIR = Path(__file__).resolve().parent.parent / "models" / "sentiment_finetuned"
LABELS = ["negative", "neutral", "positive"]  # sama nga order sa training
MAX_LEN = 128

_tokenizer = None
_model = None


def _load():
    global _tokenizer, _model
    if _model is None:
        if not MODEL_DIR.exists():
            raise RuntimeError(f"Wala ang model sa {MODEL_DIR}. Run una ang train_sentiment.py.")
        _tokenizer = AutoTokenizer.from_pretrained(MODEL_DIR)
        _model = AutoModelForSequenceClassification.from_pretrained(MODEL_DIR)
        _model.eval()
    return _tokenizer, _model


def predict_batch(texts):
    tok, model = _load()
    enc = tok(texts, truncation=True, max_length=MAX_LEN, padding=True, return_tensors="pt")
    with torch.no_grad():
        probs = torch.softmax(model(**enc).logits, dim=-1).tolist()

    results = []
    for p in probs:
        best = max(range(len(p)), key=lambda i: p[i])
        results.append({
            "label": LABELS[best],
            "confidence": round(p[best], 4),
            "scores": {LABELS[i]: round(p[i], 4) for i in range(len(LABELS))},
        })
    return results


def predict(text):
    return predict_batch([text])[0]
