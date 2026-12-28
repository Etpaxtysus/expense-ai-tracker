"""
On-Device Vision-Language Model Benchmark Runner (Ollama) for Expense AI Tracker.

Runs one or more local Ollama vision models against labeled receipt photos in
benchmark/ground_truth_receipts.json, using the same Indonesian JSON extraction
schema as lib/core/services/receipt_ai_service.dart.

Examples:
    python benchmark/run_receipt_benchmark.py --models qwen3-vl:2b
    python benchmark/run_receipt_benchmark.py --models qwen3-vl:2b gemma3:4b qwen2.5vl:3b
    python benchmark/run_receipt_benchmark.py --models qwen3-vl:2b --think true --prompt-mode few_shot
    python benchmark/run_receipt_benchmark.py --models qwen3-vl:2b --max-dim 720 --jpeg-quality 65
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import time
from datetime import datetime
from pathlib import Path
from typing import Any

import requests

ROOT = Path(__file__).resolve().parent
GT_PATH = ROOT / "ground_truth_receipts.json"
RESULTS_DIR = ROOT / "results"
OLLAMA_URL = "http://localhost:11434"

try:
    from PIL import Image  # type: ignore

    HAS_PIL = True
except ImportError:
    HAS_PIL = False


def build_prompt(prompt_mode: str, fallback_date: str) -> str:
    base_prompt = f"""Ekstrak informasi dari foto struk belanja, kwitansi, atau catatan tulisan tangan ini dan kembalikan HANYA dalam format JSON persis seperti struktur berikut:
{{
  "merchantName": "Nama toko atau warung",
  "date": "{fallback_date}",
  "category": "Pilih satu: Makanan & Minuman, Belanja Harian, Transportasi, Tagihan & Utilitas, Kesehatan, Hiburan, Lainnya",
  "totalAmount": 0,
  "notes": "Keterangan singkat jika ada",
  "items": [
    {{"name": "Nama barang", "quantity": 1, "price": 0}}
  ]
}}
Aturan:
- Ubah singkatan tulisan tangan seperti "15rb" atau "15.000" menjadi angka bulat (15000).
- Gunakan tanggal "{fallback_date}" jika tanggal tidak tertulis di struk.
- Pastikan totalAmount dan price berupa integer (angka bulat tanpa titik/koma).
- totalAmount harus mengambil GRAND TOTAL / TOTAL BAYAR akhir (setelah diskon, pajak/PPN, atau service charge jika ada).
- Kembalikan HANYA JSON valid tanpa teks tambahan atau penjelasan."""

    if prompt_mode == "few_shot":
        return (
            base_prompt
            + """

Contoh output yang benar:
{
  "merchantName": "Indomaret",
  "date": "2026-12-20",
  "category": "Belanja Harian",
  "totalAmount": 27500,
  "notes": "Diskon Rp 2.000",
  "items": [
    {"name": "Aqua 600ml", "quantity": 2, "price": 4000},
    {"name": "Roti Tawar", "quantity": 1, "price": 19500}
  ]
}"""
        )
    return base_prompt


def encode_image(image_path: Path, max_dim: int, jpeg_quality: int) -> tuple[str, int, str]:
    """Return (base64_str, payload_bytes, resolution_label)."""
    if max_dim > 0 and HAS_PIL:
        with Image.open(image_path) as img:
            img = img.convert("RGB")
            img.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)
            buf = io.BytesIO()
            img.save(buf, format="JPEG", quality=jpeg_quality)
            raw = buf.getvalue()
            res_label = f"{img.width}x{img.height} (q{jpeg_quality})"
    else:
        raw = image_path.read_bytes()
        res_label = "original"
        if max_dim > 0 and not HAS_PIL:
            res_label = "original (Pillow not installed)"

    return base64.b64encode(raw).decode("utf-8"), len(raw), res_label


def get_ollama_model_sizes(ollama_url: str) -> dict[str, float]:
    try:
        resp = requests.get(f"{ollama_url}/api/tags", timeout=10)
        resp.raise_for_status()
        sizes: dict[str, float] = {}
        for m in resp.json().get("models", []):
            name = m.get("name", "")
            size_gb = round(m.get("size", 0) / (1024**3), 2)
            sizes[name] = size_gb
        return sizes
    except Exception:
        return {}


def parse_json_response(raw_text: str) -> tuple[dict[str, Any] | None, bool, bool, str | None]:
    """Return (parsed_dict, raw_valid, cleaned_valid, error_msg)."""
    raw_valid = False
    try:
        parsed = json.loads(raw_text)
        if isinstance(parsed, dict):
            return parsed, True, True, None
    except Exception:
        pass

    cleaned = raw_text.strip()
    if "```" in cleaned:
        cleaned = cleaned.replace("```json", "").replace("```JSON", "").replace("```", "").strip()

    # Fallback: extract first {...} block if model added prose around JSON
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start != -1 and end != -1 and end > start:
        candidate = cleaned[start : end + 1]
    else:
        candidate = cleaned

    try:
        parsed = json.loads(candidate)
        if isinstance(parsed, dict):
            return parsed, raw_valid, True, None
        return None, raw_valid, False, "Parsed JSON is not an object"
    except Exception as exc:
        return None, raw_valid, False, str(exc)


def call_ollama_vision(
    ollama_url: str,
    model: str,
    prompt: str,
    image_b64: str,
    temperature: float,
    think: str,
    timeout: int,
) -> dict[str, Any]:
    payload: dict[str, Any] = {
        "model": model,
        "messages": [
            {
                "role": "user",
                "content": prompt,
                "images": [image_b64],
            }
        ],
        "stream": False,
        "format": "json",
        "options": {
            "temperature": temperature,
        },
    }

    if think == "false":
        payload["think"] = False
    elif think == "true":
        payload["think"] = True

    t0 = time.perf_counter()
    resp = requests.post(f"{ollama_url}/api/chat", json=payload, timeout=timeout)
    wall_ms = (time.perf_counter() - t0) * 1000.0
    resp.raise_for_status()
    data = resp.json()

    message = data.get("message", {})
    content = message.get("content", "") or ""
    thinking = message.get("thinking", "") or ""

    eval_count = data.get("eval_count", 0) or 0
    eval_duration_ns = data.get("eval_duration", 0) or 0
    tok_per_sec = (
        round(eval_count / (eval_duration_ns / 1e9), 2)
        if eval_duration_ns > 0
        else 0.0
    )

    return {
        "raw_content": content,
        "thinking_chars": len(thinking),
        "wall_ms": round(wall_ms, 1),
        "total_duration_ms": round((data.get("total_duration", 0) or 0) / 1e6, 1),
        "load_duration_ms": round((data.get("load_duration", 0) or 0) / 1e6, 1),
        "prompt_eval_count": data.get("prompt_eval_count", 0) or 0,
        "eval_count": eval_count,
        "tokens_per_sec": tok_per_sec,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Benchmark local Ollama VLMs on receipt photos")
    parser.add_argument(
        "--models",
        nargs="+",
        required=True,
        help="Ollama model names (e.g. qwen3-vl:2b gemma3:4b)",
    )
    parser.add_argument(
        "--dataset",
        type=Path,
        default=GT_PATH,
        help="Path to ground_truth_receipts.json",
    )
    parser.add_argument(
        "--prompt-mode",
        choices=["zero_shot", "few_shot"],
        default="zero_shot",
        help="Prompting strategy to evaluate",
    )
    parser.add_argument(
        "--think",
        choices=["auto", "false", "true"],
        default="false",
        help="Ollama thinking mode (false recommended for fast JSON extraction; compare true vs false for ablation)",
    )
    parser.add_argument(
        "--max-dim",
        type=int,
        default=0,
        help="Resize longest side to max-dim pixels before sending (e.g. 720 to match Flutter app; 0 = original)",
    )
    parser.add_argument(
        "--jpeg-quality",
        type=int,
        default=65,
        help="JPEG compression quality when --max-dim > 0 (default 65, matching Flutter app)",
    )
    parser.add_argument("--temperature", type=float, default=0.1)
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--ollama-url", type=str, default=OLLAMA_URL)
    parser.add_argument(
        "--limit",
        type=int,
        default=0,
        help="Optional max number of samples to run (0 = all labeled samples)",
    )
    args = parser.parse_args()

    if not args.dataset.exists():
        raise SystemExit(
            f"Dataset not found: {args.dataset}\nRun `python benchmark/init_dataset.py` first."
        )

    dataset = json.loads(args.dataset.read_text(encoding="utf-8"))
    all_samples = dataset.get("samples", [])
    labeled_samples = [
        s for s in all_samples
        if s.get("ground_truth", {}).get("totalAmount", 0) > 0
    ]

    if not labeled_samples:
        raise SystemExit(
            "No labeled samples found (totalAmount > 0). Fill ground_truth_receipts.json first."
        )

    if args.limit > 0:
        labeled_samples = labeled_samples[: args.limit]

    model_sizes = get_ollama_model_sizes(args.ollama_url)
    RESULTS_DIR.mkdir(parents=True, exist_ok=True)
    run_id = datetime.now().strftime("%Y%m%d_%H%M%S")
    fallback_date = datetime.now().strftime("%Y-%m-%d")
    prompt = build_prompt(args.prompt_mode, fallback_date)

    run_record: dict[str, Any] = {
        "run_id": run_id,
        "timestamp": datetime.now().isoformat(),
        "config": {
            "models": args.models,
            "prompt_mode": args.prompt_mode,
            "think": args.think,
            "max_dim": args.max_dim,
            "jpeg_quality": args.jpeg_quality,
            "temperature": args.temperature,
            "sample_count": len(labeled_samples),
        },
        "model_sizes_gb": {m: model_sizes.get(m) for m in args.models},
        "results": [],
    }

    print(f"Running benchmark on {len(labeled_samples)} receipt(s) across {len(args.models)} model(s)...")

    for model in args.models:
        size_gb = model_sizes.get(model, "unknown")
        print(f"\n=== Model: {model} ({size_gb} GB) | prompt={args.prompt_mode} | think={args.think} ===")

        for idx, sample in enumerate(labeled_samples, start=1):
            img_path = ROOT / sample["image"]
            if not img_path.exists():
                print(f"  [{idx}/{len(labeled_samples)}] SKIP missing file: {img_path}")
                continue

            img_b64, payload_bytes, res_label = encode_image(
                img_path, args.max_dim, args.jpeg_quality
            )
            gt = sample["ground_truth"]

            print(
                f"  [{idx}/{len(labeled_samples)}] {sample['id']} ({sample.get('receiptType', 'unknown')}, "
                f"{payload_bytes / 1024:.1f} KB, {res_label})...",
                end=" ",
                flush=True,
            )

            try:
                api_res = call_ollama_vision(
                    ollama_url=args.ollama_url,
                    model=model,
                    prompt=prompt,
                    image_b64=img_b64,
                    temperature=args.temperature,
                    think=args.think,
                    timeout=args.timeout,
                )
                parsed, raw_valid, cleaned_valid, parse_err = parse_json_response(
                    api_res["raw_content"]
                )
                pred_total = parsed.get("totalAmount") if parsed else None
                status = "OK" if cleaned_valid else "JSON_ERR"
                print(
                    f"{status} | pred={pred_total} vs gt={gt['totalAmount']} | "
                    f"{api_res['wall_ms'] / 1000:.2f}s ({api_res['tokens_per_sec']} tok/s)"
                )

                run_record["results"].append(
                    {
                        "model": model,
                        "sample_id": sample["id"],
                        "image": sample["image"],
                        "receipt_type": sample.get("receiptType", "unknown"),
                        "payload_kb": round(payload_bytes / 1024.0, 1),
                        "resolution": res_label,
                        "ground_truth": gt,
                        "prediction": parsed,
                        "raw_content": api_res["raw_content"],
                        "raw_json_valid": raw_valid,
                        "cleaned_json_valid": cleaned_valid,
                        "parse_error": parse_err,
                        "metrics": {
                            "wall_ms": api_res["wall_ms"],
                            "total_duration_ms": api_res["total_duration_ms"],
                            "load_duration_ms": api_res["load_duration_ms"],
                            "prompt_eval_count": api_res["prompt_eval_count"],
                            "eval_count": api_res["eval_count"],
                            "tokens_per_sec": api_res["tokens_per_sec"],
                            "thinking_chars": api_res["thinking_chars"],
                        },
                    }
                )
            except Exception as exc:
                print(f"ERROR: {exc}")
                run_record["results"].append(
                    {
                        "model": model,
                        "sample_id": sample["id"],
                        "image": sample["image"],
                        "receipt_type": sample.get("receiptType", "unknown"),
                        "payload_kb": round(payload_bytes / 1024.0, 1),
                        "resolution": res_label,
                        "ground_truth": gt,
                        "prediction": None,
                        "raw_content": "",
                        "raw_json_valid": False,
                        "cleaned_json_valid": False,
                        "parse_error": str(exc),
                        "metrics": None,
                    }
                )

    out_path = RESULTS_DIR / f"receipt_run_{run_id}.json"
    out_path.write_text(
        json.dumps(run_record, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(f"\nSaved raw results to: {out_path}")
    print(f"Next step: python benchmark/evaluate_results.py {out_path}")


if __name__ == "__main__":
    main()
