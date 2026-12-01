"""
Fine-tune cardiffnlp/twitter-xlm-roberta-base-sentiment gamit ang FiReCS.

  - Train: FiReCS train split
  - Evaluate: FiReCS test split (wala gigamit sa training)
  - Optional: --test_csv para sa inyong sariling labeled reviews (text,label)

Ilumnay (sulod sa backend folder, naa ang (venv)):
  Quick test:  python train_sentiment.py --max_samples 300 --epochs 1
  Full run:    python train_sentiment.py

Output: models/sentiment_finetuned/
"""

import argparse
import csv
import numbers
import random

import torch
from datasets import Dataset, load_dataset
from transformers import (
    AutoModelForSequenceClassification,
    AutoTokenizer,
    DataCollatorWithPadding,
    Trainer,
    TrainingArguments,
)

BASE_MODEL = "cardiffnlp/twitter-xlm-roberta-base-sentiment"
DATASET_NAME = "ccosme/FiReCS"
LABELS = ["negative", "neutral", "positive"]
LABEL2ID = {name: i for i, name in enumerate(LABELS)}
OUT_DIR = "models/sentiment_finetuned"
MAX_LEN = 128

TEXT_CANDIDATES = [
    "text",
    "review",
    "review_text",
    "sentence",
    "content",
]

LABEL_CANDIDATES = [
    "label",
    "sentiment",
    "labels",
    "class",
]


def normalize_label(value):
    """Ibalhin ang label ngadto sa 0 (negative), 1 (neutral), 2 (positive)."""

    if isinstance(value, numbers.Number):
        idx = int(value)

        if idx not in (0, 1, 2):
            raise ValueError(
                f"Label gawas sa 0-2: {value!r}"
            )

        return idx

    v = str(value).strip().lower()

    if v in LABEL2ID:
        return LABEL2ID[v]

    if v.replace(".", "", 1).isdigit():
        return int(float(v))

    raise ValueError(
        f"Dili ma-recognize nga label: {value!r}"
    )


def pick_column(columns, candidates, given):

    if given:
        return given

    for c in candidates:
        if c in columns:
            return c

    raise ValueError(
        f"Walay column nga kaplag. Columns: {columns}. "
        "Gamita ang --text_col / --label_col."
    )


def load_split_rows(split, args):

    ds = load_dataset(
        DATASET_NAME,
        split=split,
    )

    text_col = pick_column(
        ds.column_names,
        TEXT_CANDIDATES,
        args.text_col,
    )

    label_col = pick_column(
        ds.column_names,
        LABEL_CANDIDATES,
        args.label_col,
    )

    rows = []

    for ex in ds:

        text = ex[text_col]

        if text is None or not str(text).strip():
            continue

        rows.append(
            (
                str(text),
                normalize_label(ex[label_col]),
            )
        )

    counts = {}

    for _, l in rows:
        counts[l] = counts.get(l, 0) + 1

    print(
        f"[{split}] {len(rows)} rows | "
        f"label distribution (0=neg, 1=neu, 2=pos): {counts}"
    )

    return rows


def load_csv_rows(path):

    rows = []

    with open(path, encoding="utf-8") as f:

        for r in csv.DictReader(f):

            if r.get("text") and r.get("label"):

                rows.append(
                    (
                        r["text"].strip(),
                        normalize_label(
                            r["label"].strip()
                        ),
                    )
                )

    return rows


def metrics_from_preds(preds, labels):

    acc = sum(
        p == l
        for p, l in zip(preds, labels)
    ) / len(labels)

    f1_scores = []

    for c in range(len(LABELS)):

        tp = sum(
            p == c and l == c
            for p, l in zip(preds, labels)
        )

        fp = sum(
            p == c and l != c
            for p, l in zip(preds, labels)
        )

        fn = sum(
            p != c and l == c
            for p, l in zip(preds, labels)
        )

        precision = (
            tp / (tp + fp)
            if tp + fp
            else 0.0
        )

        recall = (
            tp / (tp + fn)
            if tp + fn
            else 0.0
        )

        f1 = (
            2 * precision * recall / (precision + recall)
            if precision + recall
            else 0.0
        )

        f1_scores.append(f1)

    return acc, sum(f1_scores) / len(f1_scores)


def evaluate(model, tok, rows, name):

    model.eval()

    preds = []

    with torch.no_grad():

        for i in range(0, len(rows), 32):

            batch = rows[i:i + 32]

            enc = tok(
                [t for t, _ in batch],
                truncation=True,
                max_length=MAX_LEN,
                padding=True,
                return_tensors="pt",
            )

            preds += model(
                **enc
            ).logits.argmax(-1).tolist()

    acc, macro_f1 = metrics_from_preds(
        preds,
        [l for _, l in rows],
    )

    print(
        f"[{name}] samples={len(rows)}  "
        f"accuracy={acc:.3f}  "
        f"macro_f1={macro_f1:.3f}"
    )

    return acc, macro_f1


def main():

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "--text_col",
        default=None,
    )

    parser.add_argument(
        "--label_col",
        default=None,
    )

    parser.add_argument(
        "--test_csv",
        default=None,
        help="Optional: inyong labeled reviews (text,label)",
    )

    parser.add_argument(
        "--max_samples",
        type=int,
        default=0,
        help="0 = tanan (para sa quick test)",
    )

    parser.add_argument(
        "--epochs",
        type=int,
        default=2,
    )

    parser.add_argument(
        "--lr",
        type=float,
        default=2e-5,
    )

    args = parser.parse_args()

    print(
        f"Nag-download sa {DATASET_NAME} ..."
    )

    train_rows = load_split_rows(
        "train",
        args,
    )

    test_rows = load_split_rows(
        "test",
        args,
    )

    random.Random(42).shuffle(train_rows)

    if args.max_samples:

        train_rows = train_rows[
            :args.max_samples
        ]

        test_rows = test_rows[
            :max(args.max_samples // 4, 50)
        ]

    print(
        f"Train: {len(train_rows)}  |  "
        f"Test (official split): {len(test_rows)}"
    )

    tok = AutoTokenizer.from_pretrained(
        BASE_MODEL
    )

    model = AutoModelForSequenceClassification.from_pretrained(
        BASE_MODEL,
        num_labels=3,
    )

    print(
        "\n=== Baseline (before fine-tuning) ==="
    )

    evaluate(
        model,
        tok,
        test_rows,
        "baseline test",
    )

    custom_rows = (
        load_csv_rows(args.test_csv)
        if args.test_csv
        else None
    )

    if custom_rows:

        evaluate(
            model,
            tok,
            custom_rows,
            "baseline your-test",
        )

    enc = tok(
        [t for t, _ in train_rows],
        truncation=True,
        max_length=MAX_LEN,
    )

    train_ds = Dataset.from_dict({
        "input_ids": enc["input_ids"],
        "attention_mask": enc["attention_mask"],
        "labels": [
            l for _, l in train_rows
        ],
    })

    training_args = TrainingArguments(
        output_dir="checkpoints",
        num_train_epochs=args.epochs,
        per_device_train_batch_size=8,
        learning_rate=args.lr,
        weight_decay=0.01,
        logging_steps=50,
        save_strategy="no",
        report_to="none",
    )

    trainer = Trainer(
        model=model,
        args=training_args,
        train_dataset=train_ds,
        data_collator=DataCollatorWithPadding(tok),
    )

    print("\n=== Training ===")

    trainer.train()

    print(
        "\n=== Pagkatapos sa training ==="
    )

    evaluate(
        model,
        tok,
        test_rows,
        "finetuned test",
    )

    if custom_rows:

        evaluate(
            model,
            tok,
            custom_rows,
            "finetuned your-test",
        )

    model.save_pretrained(OUT_DIR)

    tok.save_pretrained(OUT_DIR)

    print(
        f"\nNa-save ang model sa: {OUT_DIR}"
    )


if __name__ == "__main__":
    main()