"""Plot root size and total merge reads for the cyclic workload in Table 2."""

import csv
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[1]
FIGURE = ROOT / "docs/figures/merge-cost.svg"
ORDERS = {"chain": "Fold", "two-level": "Two levels", "binary": "Balanced"}


def observations(release):
    with (ROOT / f"lower/spark{release}.csv").open() as source:
        return {
            row["schedule"]: (int(row["samples"]), int(row["merge_input_tuples"]))
            for row in csv.DictReader(source)
            if (row["data"], row["N"], row["b"], row["P"]) == ("striped", "51200", "50", "1024")
        }


def chart():
    rows = observations("355")
    if rows != observations("430") or rows.keys() != ORDERS.keys():
        raise ValueError("Check the archived cyclic probes")
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 206" role="img">',
           '<title>Spark summaries of 51,200 cyclically partitioned integers</title>',
           '<rect width="960" height="206" rx="10" fill="#f5f8fa"/>',
           '<g font-family="DejaVu Sans, sans-serif" font-size="16" fill="#20364a">']
    for x, title in [(24, "Merge order"), (170, "Tuples at the root"), (560, "Tuples read across the tree")]:
        svg.append(f'<text x="{x}" y="35" font-weight="bold">{title}</text>')
    for i, (order, label) in enumerate(ORDERS.items()):
        y = 76 + i * 46
        svg.append(f'<text x="24" y="{y}">{label}</text>')
        for value, x, scale, color, end in [
            (rows[order][0], 170, 51200, "#007973", 489),
            (rows[order][1], 560, max(r[1] for r in rows.values()), "#bd531d", 934),
        ]:
            width = 245 * value / scale
            svg.extend([
                f'<rect x="{x}" y="{y-14}" width="245" height="16" fill="#e0e8ee"/>',
                f'<rect x="{x}" y="{y-14}" width="{width:.2f}" height="16" fill="{color}"/>',
                f'<text x="{end}" y="{y}" text-anchor="end">{value:,}</text>',
            ])
    return "\n".join([*svg, "</g>", "</svg>", ""])


if __name__ == "__main__":
    if sys.argv[1:] == ["--check"]:
        if FIGURE.read_text() != chart():
            sys.exit("Figure differs from the archived observations")
    elif not sys.argv[1:]:
        FIGURE.write_text(chart())
    else:
        sys.exit("Usage: python3 scripts/figure.py [--check]")
