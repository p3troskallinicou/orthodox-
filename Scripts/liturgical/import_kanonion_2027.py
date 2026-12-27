#!/usr/bin/env python3
"""Reproduce the Patriarchate's Sunday index, separately from Greek certification."""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import json
from pathlib import Path
import re

from liturgical_release_gate import PENDING_STATUS, year_sundays

ROOT = Path(__file__).resolve().parents[2]
TABLE = ROOT / "Documentation/liturgical-review/kanonion-2027.tsv"
OUTPUT = ROOT / "Klimax/LiturgicalData/kanonion-2027.json"
PDF_SHA256 = "f9b981122e892a8e061df86b911b65af046d4fb70d4dbafa53fbbb0460183805"
SOURCE_FIELDS = ("date", "gospel_label", "apostle_label", "tone", "matins")
TONES = {"αʹ": 1, "βʹ": 2, "γʹ": 3, "δʹ": 4, "πλ. αʹ": 5, "πλ. βʹ": 6,
         "βαρὺς": 7, "πλ. δʹ": 8, "---": None}
MATINS = {s + "ʹ": i for i, s in enumerate("Α Β Γ Δ Ε ΣΤ Ζ Η Θ Ι ΙΑ".split(), 1)}
MATINS["Ὄρθρου"] = None  # Proper festal Gospel, not a numbered resurrection reading.
GOSPELS = {"Matthew": "Ματθ.", "Mark": "Μάρκ.", "Luke": "Λουκ.", "John": "Ἰω."}
EPISTLES = {
    "acts": "Πράξ.", "romans": "Ρωμ.", "1corinthians": "Α΄ Κορ.",
    "2corinthians": "Β΄ Κορ.", "galatians": "Γαλ.", "ephesians": "Ἐφεσ.",
    "philippians": "Φιλιπ.", "1timothy": "Α΄ Τιμ.", "2timothy": "Β΄ Τιμ.",
    "titus": "Τίτ.", "hebrews": "Ἑβρ.", "1john": "Α΄ Ἰω.",
}


def extract_pdf(path):
    """Compare the original table cells, with no inferred weekly progression."""
    if hashlib.sha256(path.read_bytes()).hexdigest() != PDF_SHA256:
        raise ValueError("Unexpected edition. Reconcile any changes before importing.")
    import pdfplumber  # Only required to recheck the original PDF.

    with pdfplumber.open(path) as document:
        header, *months = document.pages[0].extract_table()
        if len(months) != 12 or header[2:] != ["ΕΥΑΓΓΕΛΙΟΝ", "ΑΠΟΣΤΟΛΟΣ", "ΗΧΟΣ", "ΕΩΘ."]:
            raise ValueError("Unexpected Kanonion layout")
        for month, cells in enumerate(months, 1):
            columns = [column.splitlines() for column in cells[1:]]
            if len({len(column) for column in columns}) != 1:
                raise ValueError(f"Unaligned cells for month {month}")
            for day, gospel, apostle, tone, matins in zip(*columns):
                yield (dt.date(2027, month, int(day)).isoformat(), gospel, apostle, tone, matins)


def passage(value, books):
    book, ref = value.split()
    part = r"[1-9]\d*(?:-(?:[1-9]\d*:)?[1-9]\d*)?"
    if not all(re.fullmatch(rf"[1-9]\d*:{part}(?:,{part})*", group) for group in ref.split(";")):
        raise ValueError(f"Malformed reference {value}")
    display = ref.replace("-", "–").replace(";", ",").replace(",", ", ")
    return {"book": book, "ref": ref, "display_el": f"{books[book]} {display}"}


def build(pdf=None):
    with TABLE.open(encoding="utf-8", newline="") as source:
        rows = list(csv.DictReader(source, delimiter="\t"))
    if [r["date"] for r in rows] != [d.isoformat() for d in year_sundays(2027)]:
        raise ValueError("Expected all Sundays of 2027, once each, in order")
    if pdf and list(extract_pdf(pdf)) != [tuple(r[k] for k in SOURCE_FIELDS) for r in rows]:
        raise ValueError("An assignment or chant differs from the original Kanonion")

    result = []
    for r in rows:
        # Normalize Latin lookalikes and variant numeral marks only for display.
        title = r["gospel_label"].translate(str.maketrans("AEZʹ", "ΑΕΖ΄"))
        row = {
            "date": r["date"],
            "echos": TONES[r["tone"]],
            "eothinon": MATINS[r["matins"]],
            "liturgical_occasion": title,
            "apostle": passage(r["apostle"], EPISTLES),
            "gospel": passage(r["gospel"], GOSPELS),
            "readings_verification_status": PENDING_STATUS,
            "readings_source_organisation": "Οἰκουμενικὸν Πατριαρχεῖον",
            "readings_source_edition": "Κανόνιον τοῦ σωτηρίου ἔτους 2027 (Σεπτέμβριος 2026)",
            "readings_source_page": "1",
        }
        if r["additional_gospel"]:
            row["additional_gospels"] = [passage(r["additional_gospel"], GOSPELS)]
        result.append(row)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pdf", type=Path, help="Compare the 260 source cells with the original PDF")
    parser.add_argument("--write", action="store_true", help="Update the pending Sunday index")
    args = parser.parse_args()
    content = json.dumps(build(args.pdf), ensure_ascii=False, indent=2) + "\n"
    if args.write:
        if OUTPUT.exists() and any(r.get("readings_verification_status") != PENDING_STATUS
                                   for r in json.loads(OUTPUT.read_text(encoding="utf-8"))):
            parser.error("Refusing to overwrite a reviewed calendar")
        OUTPUT.write_text(content, encoding="utf-8")
    elif OUTPUT.read_text(encoding="utf-8") != content:
        parser.error("Bundled Sunday index differs from the source table")
    print("52 Sundays of 2027. Church of Greece review pending.")
