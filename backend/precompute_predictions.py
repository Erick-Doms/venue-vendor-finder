"""
Pre-compute sentiment predictions for all reviews directly to PostgreSQL database.

Execution inside backend folder with active venv:
    python precompute_predictions.py

This script populates:
- predicted_sentiment (positive, neutral, negative)
- confidence (e.g. 0.9821)
in your PostgreSQL reviews table to achieve instant loading on Flutter Analytics!
"""

import os
import sys
from pathlib import Path

# Ensure app package is accessible
CURRENT_DIR = Path(__file__).resolve().parent
if str(CURRENT_DIR) not in sys.path:
    sys.path.insert(0, str(CURRENT_DIR))

# Database session, models, and sentiment inference imports
from app.database import SessionLocal
from app.models import Review
from app.sentiment import predict_batch

BATCH_SIZE = 32


def main():
    print("\n" + "=" * 55)
    print("VENUE VENDOR FINDER - ML SENTIMENT PRECOMPUTE")
    print("=" * 55)

    db = SessionLocal()
    try:
        # 1. Fetch all reviews that have no prediction yet (NULL or empty)
        print("Checking PostgreSQL database for pending reviews...")
        null_reviews = (
            db.query(Review)
            .filter(
                (Review.predicted_sentiment == None)
                | (Review.predicted_sentiment == "")
            )
            .all()
        )

        total = len(null_reviews)
        print(f"Found: {total} reviews requiring ML prediction.")

        if total == 0:
            print("\nDatabase is already up to date! No NULL predictions found.")
            print("Analytics screen will load instantly.\n")
            return

        # 2. Batch inference using XLM-RoBERTa model
        print(f"\nStarting XLM-RoBERTa inference pipeline (Batch size: {BATCH_SIZE})...")
        texts = [r.review_text for r in null_reviews]
        results = []

        for i in range(0, total, BATCH_SIZE):
            batch_texts = texts[i : i + BATCH_SIZE]
            batch_results = predict_batch(batch_texts)
            results.extend(batch_results)
            current_done = min(i + BATCH_SIZE, total)
            percent = (current_done / total) * 100
            print(f"   Progress: {current_done}/{total} reviews ({percent:.1f}%)")

        # 3. Assign predicted values back to review model instances
        print("\nAssigning predictions to database records...")
        for r, p in zip(null_reviews, results):
            r.predicted_sentiment = p["label"]
            r.confidence = float(p["confidence"])

        # 4. Commit all updates to PostgreSQL
        print("Saving and committing updates to PostgreSQL database...")
        db.commit()

        print("\n" + "=" * 55)
        print(f"SUCCESS: Successfully updated and saved {total} reviews!")
        print("=" * 55)
        print("The Flutter Analytics screen will now load instantly!\n")

    except Exception as error:
        db.rollback()
        print(f"\nAn error occurred: {error}")
        print("Database transaction has been rolled back safely.")
        raise error
    finally:
        db.close()


if __name__ == "__main__":
    main()