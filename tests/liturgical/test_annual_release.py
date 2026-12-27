"""Negative publication tests: never turn absent evidence into verified content."""
import csv
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Scripts/liturgical"))
from liturgical_release_gate import audit, template, year_sundays, official_pdf
from publish_reviewed_year import compile_year
from import_kanonion_2027 import build as build_kanonion_2027


class AnnualReleaseTests(unittest.TestCase):
    def test_supplied_year_remains_partial(self):
        report = audit(2026, ROOT / "Klimax")
        self.assertFalse(report["release_allowed"])
        self.assertEqual(report["source_checked"], 51)
        self.assertEqual(report["pending"], 0)
        self.assertEqual(report["announced_previous_week_only"], 1)

    def test_missing_future_years_are_blocked(self):
        for year in [2028, 2030]:
            report = audit(year, ROOT / "Klimax")
            self.assertFalse(report["release_allowed"])
            self.assertEqual(report["pending"], len(list(year_sundays(year))))

    def test_patriarchal_sundays_remain_distinct_from_greek_certification(self):
        readings = json.loads((ROOT / "Klimax/LiturgicalData/kanonion-2027.json").read_text())
        self.assertEqual(readings, build_kanonion_2027())
        self.assertEqual([r["date"] for r in readings], [d.isoformat() for d in year_sundays(2027)])
        self.assertTrue(all(r["readings_source_organisation"] == "Οἰκουμενικὸν Πατριαρχεῖον"
                            and r["readings_source_page"] == "1" for r in readings))
        report = audit(2027, ROOT / "Klimax")
        self.assertFalse(report["release_allowed"])
        self.assertEqual(report["source_checked"], 0)
        self.assertEqual(report["pending"], 52)
        self.assertEqual(len(report["problems"]), 1, report["problems"])
        project = (ROOT / "Klimax.xcodeproj/project.pbxproj").read_text()
        self.assertIn("kanonion-2027.json in Resources", project)

    def test_2027_annual_assignments_and_exceptions(self):
        index = {r["date"][5:]: r for r in build_kanonion_2027()}
        self.assertEqual([d for d, r in index.items() if r["echos"] is None],
                         ["04-25", "05-02", "05-09", "06-20"])
        self.assertEqual([d for d, r in index.items() if r["eothinon"] is None],
                         ["04-25", "06-20", "08-15", "11-21"])
        self.assertEqual(index["01-03"]["echos"], 6)
        self.assertEqual(index["01-03"]["eothinon"], 9)
        self.assertEqual(index["05-02"]["eothinon"], 2)
        self.assertEqual(index["05-09"]["eothinon"], 1)
        self.assertEqual(index["01-17"]["apostle"]["ref"], "13:17-21")
        self.assertEqual(index["03-21"]["gospel"]["ref"], "1:44-52")
        self.assertEqual(index["08-29"]["apostle"]["ref"], "13:25-32")
        self.assertEqual(index["06-20"]["gospel"]["ref"], "7:37-52;8:12")
        self.assertEqual(index["06-27"]["gospel"]["ref"], "10:32-33,37-38;19:27-30")
        self.assertEqual(index["09-26"]["gospel"]["ref"], "19:25-27;21:24-25")
        self.assertEqual(index["10-24"]["gospel"]["ref"], "8:27-39")
        self.assertEqual(index["12-12"]["apostle"]["ref"], "5:8-19")
        self.assertEqual(index["12-12"]["gospel"]["ref"], "14:16-24")
        self.assertEqual(index["12-12"]["additional_gospels"][0]["ref"], "22:14")

    def test_empty_template_never_overwrites_published_data(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            csv_file = root / "review.csv"
            template(2027, csv_file)
            output = root / "kanonion-2027.json"
            output.write_text("existing data")
            with self.assertRaises(ValueError):
                compile_year(2027, csv_file, output)
            self.assertEqual(output.read_text(), "existing data")
            with csv_file.open(encoding="utf-8-sig") as handle:
                rows = list(csv.DictReader(handle))
            self.assertEqual(len(rows), 52)
            self.assertTrue(all(not row["gospel_ref"] for row in rows))

    def test_calendar_handles_53_sundays(self):
        self.assertEqual(len(list(year_sundays(2028))), 53)

    def test_source_urls_must_be_official_pdfs(self):
        self.assertTrue(official_pdf("https://apostoliki-diakonia.gr/wp-content/data/fk/2026/34-2026(3821).pdf"))
        for bad in ["https://apostoliki-diakonia.gr.attacker.test/a.pdf", "http://apostoliki-diakonia.gr/a.pdf", "https://apostoliki-diakonia.gr/", ""]:
            self.assertFalse(official_pdf(bad))

    def test_status_alone_is_not_evidence(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "LiturgicalData").mkdir()
            rows = json.loads((ROOT / "Klimax/LiturgicalData/kanonion-2026.json").read_text())
            for row in rows:
                row["readings_verification_status"] = "checked_primary_sunday_sheet"
                row["readings_source_organisation"] = ""
                row["readings_review_date"] = "invalid"
            (root / "LiturgicalData/kanonion-2026.json").write_text(json.dumps(rows))
            self.assertFalse(audit(2026, root)["release_allowed"])


if __name__ == "__main__":
    unittest.main()
