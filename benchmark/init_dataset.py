"""
Scan benchmark/receipts/ and create or update benchmark/ground_truth_receipts.json.

Usage:
    1. Copy your receipt photos (.jpg, .jpeg, .png, .webp) into benchmark/receipts/
    2. Run: python benchmark/init_dataset.py
    3. Fill in the ground_truth fields in benchmark/ground_truth_receipts.json
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
RECEIPTS_DIR = ROOT / "receipts"
GT_PATH = ROOT / "ground_truth_receipts.json"
IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}

VALID_CATEGORIES = [
    "Makanan & Minuman",
    "Belanja Harian",
    "Transportasi",
    "Tagihan & Utilitas",
    "Kesehatan",
    "Hiburan",
    "Lainnya",
]

VALID_RECEIPT_TYPES = [
    "thermal_clean",
    "thermal_faded",
    "restaurant_tax",
    "minimarket_long",
    "handwritten",
    "digital_invoice",
]


def main() -> None:
    RECEIPTS_DIR.mkdir(parents=True, exist_ok=True)

    existing_data: dict = {"metadata": {}, "samples": []}
    if GT_PATH.exists():
        existing_data = json.loads(GT_PATH.read_text(encoding="utf-8"))

    existing_by_image = {
        item["image"]: item for item in existing_data.get("samples", [])
    }

    images = sorted(
        p for p in RECEIPTS_DIR.iterdir()
        if p.is_file() and p.suffix.lower() in IMAGE_EXTS
    )

    samples = list(existing_data.get("samples", []))
    added = 0

    for img_path in images:
        rel_path = f"receipts/{img_path.name}"
        if rel_path in existing_by_image:
            continue

        sample_id = f"receipt_{len(samples) + 1:02d}"
        samples.append(
            {
                "id": sample_id,
                "image": rel_path,
                "receiptType": "thermal_clean",
                "notes": "",
                "ground_truth": {
                    "merchantName": "",
                    "date": "YYYY-MM-DD",
                    "category": "Makanan & Minuman",
                    "totalAmount": 0,
                    "itemCount": 1,
                },
            }
        )
        added += 1

    output = {
        "metadata": {
            "description": "Personal Indonesian receipt dataset for on-device VLM benchmarking",
            "validCategories": VALID_CATEGORIES,
            "validReceiptTypes": VALID_RECEIPT_TYPES,
        },
        "samples": samples,
    }

    GT_PATH.write_text(
        json.dumps(output, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    print(f"Found {len(images)} image(s) in {RECEIPTS_DIR}")
    print(f"Added {added} new entry/entries. Total samples: {len(samples)}")
    print(f"Dataset file ready: {GT_PATH}")
    if len(images) == 0:
        print("-> Copy your receipt photos into benchmark/receipts/ then run this script again.")


if __name__ == "__main__":
    main()
