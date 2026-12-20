"""Check the statement boundary, audit coverage and manuscript references."""

import json
from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[1]
PALOMAR = ROOT / "Palomar"
LIB = ROOT / "SparkQuantile"
DOCS = ROOT / "docs"


def check(condition, message):
    if not condition:
        sys.exit(message)


def statements(text):
    namespace = "SparkQuantileChallenge"
    headers = re.findall(r"^theorem (\w+)(.*?) := by\n", text, re.M | re.S)
    return [(f"{namespace}.{name}", signature) for name, signature in headers]


def check_comparison():
    cfg = json.loads((PALOMAR / "comparator.json").read_text())
    challenge = (PALOMAR / "Challenge.lean").read_text()
    solution = (PALOMAR / "Solution.lean").read_text()
    metadata = (PALOMAR / "formalization.yaml").read_text()
    definitions = (LIB / "Defs.lean").read_text().split("@[expose]", 1)[1]
    shared = challenge.split("@[expose]", 1)[1].split("open SparkQuantile\n", 1)[0]
    check(definitions.strip() == shared.strip(), "Challenge and Defs.lean disagree")
    check(cfg["challenge_module"] == "Palomar.Challenge", "Unexpected Challenge module")
    check(cfg["solution_module"] == "Palomar.Solution", "Unexpected Solution module")
    check(statements(challenge) == statements(solution), "Challenge and Solution signatures differ")
    names = [name for name, _ in statements(challenge)]
    check(names and len(names) == len(set(names)), "Missing or duplicate statements")
    check(names == cfg["theorem_names"], "Comparator targets differ from the statements")
    check(names == re.findall(r"^      lean: (\S+)", metadata, re.M), "Metadata alignment differs")
    modules = re.findall(r"^      module: (\S+)", metadata, re.M)
    check(modules == [cfg["solution_module"]] * len(names), "Metadata module mismatch")


def check_audit():
    modules = {"SparkQuantile", "Palomar.Solution"}
    for path in LIB.rglob("*.lean"):
        modules.add(".".join(path.relative_to(ROOT).with_suffix("").parts))
    audit = (ROOT / "scripts/Audit.lean").read_text()
    check(modules == set(re.findall(r"^import all (\S+)", audit, re.M)), "Audit imports differ")
    for name in modules:
        path = ROOT / (name.replace(".", "/") + ".lean")
        check(not re.search(r"\b(sorry|admit|axiom|native_decide|implemented_by)\b", path.read_text()),
              f"Check proof placeholders or axiom declarations in {path}")


def check_results():
    paper = "\n".join(p.read_text() for p in (DOCS / "paper").glob("*.tex"))
    labels = re.findall(
        r"\\begin\{(?:theorem|lemma|corollary|proposition)\}(?:\[[^\]]*\])?\\label\{([^}]+)\}",
        paper,
    )
    guide = (DOCS / "results.md").read_text()
    check(labels, "No manuscript result labels found")
    for label in labels:
        check(f"`{label}`" in guide, f"Missing manuscript result {label} in docs/results.md")


if __name__ == "__main__":
    check_comparison()
    check_audit()
    check_results()
    print("PASS. Statement signatures, definitions, comparison targets, audit imports and result labels agree.")
