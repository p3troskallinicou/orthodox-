import json
import subprocess
import sys
import unittest
import unicodedata
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
QUIZZES_PATH = ROOT / "Klimax" / "saint-quizzes.json"
SAINTS_PATH = ROOT / "Klimax" / "saints.json"


class CuratedSaintQuizTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = json.loads(QUIZZES_PATH.read_text(encoding="utf-8"))
        saints_data = json.loads(SAINTS_PATH.read_text(encoding="utf-8"))
        cls.ranks = saints_data["ranks"]
        cls.saints = {
            saint["id"]: saint
            for rank in saints_data["ranks"]
            for saint in rank["saints"]
        }
        cls.saint_ids = set(cls.saints)

    def test_every_saint_has_bundled_hymn_text(self):
        for key, saint in self.saints.items():
            with self.subTest(saint=key):
                self.assertTrue(saint["apolytikion"]["textEl"].strip())

    def test_completed_sections_have_a_quiz_for_every_entry(self):
        quiz_ids = {quiz["saintID"] for quiz in self.catalog["quizzes"]}
        for rank_id in ("apostoloi", "profitai", "ierarchai"):
            with self.subTest(section=rank_id):
                rank = next(r for r in self.ranks if r["id"] == rank_id)
                self.assertFalse({s["id"] for s in rank["saints"]} - quiz_ids)

    def test_existing_quizzes_after_the_first_incomplete_rank_remain_available(self):
        # These quizzes are scattered throughout the Venerables. The first
        # gap in the Martyrs must not become a cutoff for publication.
        published = {
            "antonios-megas", "efthymios-megas", "ioannis-klimakos", "efraim-syros",
            "maria-aigyptia", "paisios-agioreitis", "porfyrios", "serafeimsarof",
            "anthimosvagianos", "efraimkatoynakiotis", "savvasneos", "amfilochiosmakris",
            "eymeniosneos", "iosifisychastis", "arsenioskappadokis", "iakovostheoforos",
        }
        self.assertFalse(published - {quiz["saintID"] for quiz in self.catalog["quizzes"]})

    def test_published_quizzes_validate_and_all_gaps_are_reported_in_catalog_order(self):
        command = [sys.executable, str(ROOT / "Scripts" / "validate_saint_quizzes.py")]
        result = subprocess.run(command, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        quiz_ids = {quiz["saintID"] for quiz in self.catalog["quizzes"]}
        for rank in self.ranks:
            missing = [s["id"] for s in rank["saints"] if s["id"] not in quiz_ids]
            total = len(rank["saints"])
            expected = f"{rank['id']}: {total - len(missing)}/{total}"
            if missing:
                expected += f", first pending: {missing[0]}"
            self.assertIn(expected, result.stdout)
        strict = subprocess.run(command + ["--require-complete"], capture_output=True, text=True)
        self.assertEqual(strict.returncode, int(bool(self.saint_ids - quiz_ids)))

    def test_quiz_copy_is_monotonic(self):
        for quiz in self.catalog["quizzes"]:
            with self.subTest(saint=quiz["saintID"]):
                copy = json.dumps(quiz["questions"], ensure_ascii=False)
                self.assertNotRegex(unicodedata.normalize("NFD", copy),
                                    r"[\u0300\u0313\u0314\u0342\u0345]")

    def test_every_quiz_targets_a_real_saint(self):
        quiz_ids = [quiz["saintID"] for quiz in self.catalog["quizzes"]]
        self.assertEqual(len(quiz_ids), len(set(quiz_ids)))
        self.assertFalse(set(quiz_ids) - self.saint_ids)

    def test_every_published_quiz_has_ten_distinct_topics(self):
        for quiz in self.catalog["quizzes"]:
            with self.subTest(saint=quiz["saintID"]):
                questions = quiz["questions"]
                self.assertEqual(len(questions), 10)
                self.assertEqual(questions[0]["topic"], "feast")
                self.assertEqual(len({question["topic"] for question in questions}), 10)

    def test_every_question_has_three_unique_answers_and_an_explanation(self):
        for quiz in self.catalog["quizzes"]:
            for question in quiz["questions"]:
                with self.subTest(saint=quiz["saintID"], topic=question["topic"]):
                    answers = [question["correctAnswer"], *question["distractors"]]
                    self.assertEqual(len(question["distractors"]), 2)
                    self.assertEqual(len(set(answers)), 3)
                    self.assertTrue(question["prompt"].strip())
                    self.assertTrue(question["explanation"].strip())

    def test_every_quiz_has_secure_sources(self):
        for quiz in self.catalog["quizzes"]:
            with self.subTest(saint=quiz["saintID"]):
                self.assertGreaterEqual(len(set(quiz["sourceUrls"])), 2)
                self.assertTrue(all(url.startswith("https://") for url in quiz["sourceUrls"]))


if __name__ == "__main__":
    unittest.main()
