"""
Per-class evaluation: precision, recall, F1, confusion matrix.

python evaluate_model.py                              # fine-tuned sa FiReCS test split
python evaluate_model.py --model cardiffnlp/twitter-xlm-roberta-base-sentiment   # baseline
python evaluate_model.py --csv venue_reviews.csv      # inyong labeled reviews (text,label)

Output: terminal report ug eval_report.csv
"""
import argparse
import csv
from pathlib import Path

import torch
from datasets import load_dataset
from transformers import AutoModelForSequenceClassification, AutoTokenizer

MODEL_DIR = Path(__file__).resolve().parent / "models" / "sentiment_finetuned"
LABELS = ["negative", "neutral", "positive"]
LABEL2ID = {n: i for i, n in enumerate(LABELS)}


def load_firecs_test():
    ds = load_dataset("ccosme/FiReCS", split="test")
    rows = []
    for r in ds:
        text = r["review"]
        if text and str(text).strip():
            rows.append((str(text), int(float(r["label"]))))
    return rows


def load_csv(path):
    rows = []
    with open(path, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            text = (r.get("text") or "").strip()
            label = (r.get("label") or "").strip().lower()
            if not text or not label:
                continue
            rows.append((text, LABEL2ID[label] if label in LABEL2ID else int(float(label))))
    return rows


def predict_all(tok, model, texts):
    preds = []
    with torch.no_grad():
        for i in range(0, len(texts), 32):
            enc = tok(texts[i:i + 32], truncation=True, max_length=128, padding=True, return_tensors="pt")
            preds += model(**enc).logits.argmax(-1).tolist()
    return preds


def report(preds, labels, name):
    n = len(LABELS)
    cm = [[0] * n for _ in range(n)]  # rows = actual, cols = predicted
    for p, l in zip(preds, labels):
        cm[l][p] += 1

    acc = sum(cm[i][i] for i in range(n)) / len(labels)
    print(f"\n=== {name} (n={len(labels)}) ===")
    print(f"Accuracy: {acc:.3f}")

    print("\nConfusion matrix (rows = actual, cols = predicted)")
    print(" " * 12 + "  ".join(f"{l:>9}" for l in LABELS))
    for i, l in enumerate(LABELS):
        print(f"{l:>10}  " + "  ".join(f"{v:>9}" for v in cm[i]))

    print(f"\n{'class':>10} {'precision':>10} {'recall':>10} {'f1':>10} {'support':>9}")
    out, f1s = [], []
    for i, l in enumerate(LABELS):
        tp = cm[i][i]
        fp = sum(cm[j][i] for j in range(n) if j != i)
        fn = sum(cm[i][j] for j in range(n) if j != i)
        support = sum(cm[i])
        prec = tp / (tp + fp) if tp + fp else 0.0
        rec = tp / (tp + fn) if tp + fn else 0.0
        f1 = 2 * prec * rec / (prec + rec) if prec + rec else 0.0
        f1s.append(f1)
        print(f"{l:>10} {prec:>10.3f} {rec:>10.3f} {f1:>10.3f} {support:>9}")
        out.append([name, l, round(prec, 4), round(rec, 4), round(f1, 4), support])

    macro = sum(f1s) / n
    print(f"\nMacro-F1: {macro:.3f}")
    out.append([name, "macro_avg", "", "", round(macro, 4), len(labels)])
    out.append([name, "accuracy", "", "", round(acc, 4), len(labels)])
    return out


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", default=str(MODEL_DIR), help="Path sa model o HF model name")
    parser.add_argument("--csv", default=None, help="Optional: labeled reviews (text,label)")
    args = parser.parse_args()

    tok = AutoTokenizer.from_pretrained(args.model)
    model = AutoModelForSequenceClassification.from_pretrained(args.model)
    model.eval()

    all_rows = []
    firecs = load_firecs_test()
    preds = predict_all(tok, model, [t for t, _ in firecs])
    all_rows += report(preds, [l for _, l in firecs], "FiReCS test")

    if args.csv:
        custom = load_csv(args.csv)
        preds = predict_all(tok, model, [t for t, _ in custom])
        all_rows += report(preds, [l for _, l in custom], "Your labeled reviews")

    out_path = Path("eval_report.csv")
    with open(out_path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["dataset", "class", "precision", "recall", "f1", "support"])
        w.writerows(all_rows)
    print(f"\nNa-save ang report sa: {out_path.resolve()}")


if __name__ == "__main__":
    main()
