"""
Evaluate one or more receipt benchmark run JSON files and produce:
  - Console summary table
  - benchmark/results/report.md (portfolio-ready Markdown + error analysis)
  - benchmark/results/summary.csv (for charts/sheets)

Usage:
    python benchmark/evaluate_results.py benchmark/results/receipt_run_*.json
    python benchmark/evaluate_results.py   # automatically loads latest run
"""

from __future__ import annotations

import csv
import difflib
import json
import re
import sys
from collections import defaultdict
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent
RESULTS_DIR = ROOT / "results"


def normalize_text(value: Any) -> str:
    if not value:
        return ""
    return re.sub(r"[^a-z0-9]+", " ", str(value).lower()).strip()


def merchant_similarity(pred: Any, gt: Any) -> float:
    p = normalize_text(pred)
    g = normalize_text(gt)
    if not p or not g:
        return 0.0
    if g in p or p in g:
        return 1.0
    return difflib.SequenceMatcher(None, p, g).ratio()


def to_int(value: Any) -> int | None:
    if value is None or isinstance(value, bool):
        return None
    if isinstance(value, (int, float)):
        return int(round(value))
    digits = re.sub(r"[^\d]", "", str(value))
    return int(digits) if digits else None


def classify_error(row: dict[str, Any]) -> list[str]:
    tags: list[str] = []
    if not row.get("cleaned_json_valid") or not row.get("prediction"):
        return ["JSON_PARSE_ERROR"]

    pred = row["prediction"]
    gt = row["ground_truth"]

    gt_total = to_int(gt.get("totalAmount")) or 0
    pred_total = to_int(pred.get("totalAmount"))

    if pred_total is None or pred_total == 0:
        tags.append("MISSING_OR_ZERO_TOTAL")
    elif pred_total != gt_total:
        ratio = pred_total / gt_total if gt_total else 0
        if any(abs(ratio - factor) < 0.05 for factor in (0.001, 0.01, 0.1, 10, 100, 1000)):
            tags.append("SCALE_ERROR_10X_1000X")
        elif abs(pred_total - gt_total) / max(gt_total, 1) <= 0.18:
            tags.append("SUBTOTAL_OR_TAX_MISMATCH")
        else:
            tags.append("WRONG_TOTAL")

    if normalize_text(pred.get("category")) != normalize_text(gt.get("category")):
        tags.append("CATEGORY_MISMATCH")

    gt_date = str(gt.get("date", "")).strip()
    pred_date = str(pred.get("date", "")).strip()
    if gt_date and gt_date != "YYYY-MM-DD" and pred_date != gt_date:
        tags.append("DATE_MISMATCH")

    if merchant_similarity(pred.get("merchantName"), gt.get("merchantName")) < 0.65:
        tags.append("MERCHANT_MISMATCH")

    return tags or ["EXACT_ALL"]


def load_runs(paths: list[Path]) -> tuple[list[dict[str, Any]], dict[str, float | None]]:
    all_rows: list[dict[str, Any]] = []
    sizes: dict[str, float | None] = {}

    for path in paths:
        data = json.loads(path.read_text(encoding="utf-8"))
        cfg = data.get("config", {})
        run_label = f"prompt={cfg.get('prompt_mode', '?')}, think={cfg.get('think', '?')}, dim={cfg.get('max_dim', 0)}"
        for m, sz in data.get("model_sizes_gb", {}).items():
            if sz is not None:
                sizes[m] = sz
        for row in data.get("results", []):
            row = dict(row)
            row["run_config"] = run_label
            row["model_label"] = f"{row['model']} ({run_label})"
            all_rows.append(row)

    return all_rows, sizes


def main() -> None:
    if len(sys.argv) > 1:
        paths = [Path(arg) for arg in sys.argv[1:]]
    else:
        candidates = sorted(RESULTS_DIR.glob("receipt_run_*.json"))
        if not candidates:
            raise SystemExit("No benchmark run files found in benchmark/results/.")
        paths = [candidates[-1]]

    rows, sizes = load_runs(paths)
    by_model: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for row in rows:
        by_model[row["model_label"]].append(row)

    summary_rows: list[dict[str, Any]] = []
    md_lines: list[str] = [
        "# On-Device Receipt VLM Benchmark Report",
        "",
        f"Evaluated run file(s): {', '.join(p.name for p in paths)}",
        "",
        "## Overall Summary",
        "",
        "| Model & Config | Size (GB) | N | JSON Valid | Total Exact | MAPE | Merchant Sim | Date Exact | Category Acc | Avg Latency (s) | Tok/s |",
        "| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |",
    ]

    for model_label, mrows in by_model.items():
        n = len(mrows)
        base_model = mrows[0]["model"]
        size_gb = sizes.get(base_model)

        json_ok = sum(1 for r in mrows if r.get("cleaned_json_valid"))
        total_exact = 0
        apes: list[float] = []
        merch_sims: list[float] = []
        date_eligible = 0
        date_exact = 0
        cat_ok = 0
        latencies_s: list[float] = []
        tps_list: list[float] = []

        for r in mrows:
            gt = r["ground_truth"]
            pred = r.get("prediction") or {}
            gt_total = to_int(gt.get("totalAmount")) or 0
            pred_total = to_int(pred.get("totalAmount"))

            if pred_total == gt_total and gt_total > 0:
                total_exact += 1
            if pred_total is not None and gt_total > 0:
                apes.append(min(abs(pred_total - gt_total) / gt_total, 2.0) * 100.0)
            else:
                apes.append(100.0)

            merch_sims.append(merchant_similarity(pred.get("merchantName"), gt.get("merchantName")) * 100.0)

            gt_date = str(gt.get("date", "")).strip()
            if gt_date and gt_date != "YYYY-MM-DD":
                date_eligible += 1
                if str(pred.get("date", "")).strip() == gt_date:
                    date_exact += 1

            if normalize_text(pred.get("category")) == normalize_text(gt.get("category")):
                cat_ok += 1

            metrics = r.get("metrics") or {}
            if metrics.get("wall_ms"):
                latencies_s.append(metrics["wall_ms"] / 1000.0)
            if metrics.get("tokens_per_sec"):
                tps_list.append(metrics["tokens_per_sec"])

        summary = {
            "model_label": model_label,
            "size_gb": size_gb if size_gb is not None else "-",
            "n": n,
            "json_valid_pct": round(json_ok / n * 100, 1),
            "total_exact_pct": round(total_exact / n * 100, 1),
            "mape_pct": round(sum(apes) / len(apes), 1) if apes else 0.0,
            "merchant_sim_pct": round(sum(merch_sims) / len(merch_sims), 1) if merch_sims else 0.0,
            "date_exact_pct": round(date_exact / date_eligible * 100, 1) if date_eligible else 0.0,
            "category_acc_pct": round(cat_ok / n * 100, 1),
            "avg_latency_s": round(sum(latencies_s) / len(latencies_s), 2) if latencies_s else 0.0,
            "avg_tok_per_sec": round(sum(tps_list) / len(tps_list), 1) if tps_list else 0.0,
        }
        summary_rows.append(summary)

        md_lines.append(
            f"| {summary['model_label']} | {summary['size_gb']} | {summary['n']} | "
            f"{summary['json_valid_pct']}% | {summary['total_exact_pct']}% | {summary['mape_pct']}% | "
            f"{summary['merchant_sim_pct']}% | {summary['date_exact_pct']}% | {summary['category_acc_pct']}% | "
            f"{summary['avg_latency_s']}s | {summary['avg_tok_per_sec']} |"
        )

    # Breakdown by receipt type
    md_lines.extend(["", "## Accuracy by Receipt Difficulty (`receiptType`)", ""])
    for model_label, mrows in by_model.items():
        md_lines.append(f"### {model_label}")
        md_lines.append("")
        md_lines.append("| Receipt Type | N | JSON Valid | Total Exact | Avg Latency (s) |")
        md_lines.append("| :--- | :---: | :---: | :---: | :---: |")

        by_type: dict[str, list[dict[str, Any]]] = defaultdict(list)
        for r in mrows:
            by_type[r.get("receipt_type", "unknown")].append(r)

        for rtype, trows in sorted(by_type.items()):
            tn = len(trows)
            j_ok = sum(1 for r in trows if r.get("cleaned_json_valid"))
            t_ok = sum(
                1
                for r in trows
                if to_int((r.get("prediction") or {}).get("totalAmount"))
                == to_int(r["ground_truth"].get("totalAmount"))
            )
            lats = [r["metrics"]["wall_ms"] / 1000.0 for r in trows if r.get("metrics")]
            avg_lat = round(sum(lats) / len(lats), 2) if lats else 0.0
            md_lines.append(
                f"| `{rtype}` | {tn} | {j_ok}/{tn} ({j_ok/tn*100:.0f}%) | "
                f"{t_ok}/{tn} ({t_ok/tn*100:.0f}%) | {avg_lat}s |"
            )
        md_lines.append("")

    # Error analysis
    md_lines.extend(["## Error Analysis (Per-Sample Mismatches)", ""])
    for model_label, mrows in by_model.items():
        error_counts: dict[str, int] = defaultdict(int)
        mismatches = []
        for r in mrows:
            tags = classify_error(r)
            for t in tags:
                error_counts[t] += 1
            if tags != ["EXACT_ALL"]:
                mismatches.append((r, tags))

        md_lines.append(f"### {model_label}")
        md_lines.append("")
        md_lines.append(
            "Error distribution: "
            + ", ".join(f"`{k}`: {v}" for k, v in sorted(error_counts.items()))
        )
        md_lines.append("")
        if not mismatches:
            md_lines.append("All samples matched ground truth!")
        else:
            md_lines.append("| Sample | Type | GT Total | Pred Total | GT Category | Pred Category | Error Tags |")
            md_lines.append("| :--- | :--- | :---: | :---: | :--- | :--- | :--- |")
            for r, tags in mismatches:
                gt = r["ground_truth"]
                pred = r.get("prediction") or {}
                md_lines.append(
                    f"| {r['sample_id']} | `{r.get('receipt_type')}` | {gt.get('totalAmount')} | "
                    f"{pred.get('totalAmount')} | {gt.get('category')} | {pred.get('category')} | "
                    f"{', '.join(tags)} |"
                )
        md_lines.append("")

    RESULTS_DIR.mkdir(parents=True, exist_ok=True)
    report_path = RESULTS_DIR / "report.md"
    report_path.write_text("\n".join(md_lines) + "\n", encoding="utf-8")

    csv_path = RESULTS_DIR / "summary.csv"
    if summary_rows:
        with csv_path.open("w", newline="", encoding="utf-8") as f:
            writer = csv.DictWriter(f, fieldnames=list(summary_rows[0].keys()))
            writer.writeheader()
            writer.writerows(summary_rows)

    print("\n".join(md_lines[: 12 + len(summary_rows)]))
    print(f"\nFull Markdown report saved to: {report_path}")
    print(f"CSV summary saved to: {csv_path}")


if __name__ == "__main__":
    main()
