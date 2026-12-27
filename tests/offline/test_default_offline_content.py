import json
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "Klimax"


def load_json(name: str):
    return json.loads((APP / name).read_text(encoding="utf-8"))


class DefaultOfflineContentTests(unittest.TestCase):
    def test_every_prayer_is_bundled_and_readable(self):
        prayers = [
            prayer
            for category in load_json("prayers.json")["categories"]
            for prayer in category["prayers"]
        ]
        self.assertGreaterEqual(len(prayers), 64)
        self.assertTrue(all(prayer.get("status") == "complete" for prayer in prayers))
        self.assertTrue(all(prayer.get("body") for prayer in prayers))

    def test_complete_scripture_is_bundled(self):
        bible = load_json("scripture.json")
        books = [
            book
            for testament in bible["testaments"]
            for book in testament["books"]
        ]
        verses = [
            verse
            for book in books
            for chapter in book["chapters"]
            for verse in chapter["verses"]
        ]
        self.assertEqual(len(books), 79)
        self.assertGreaterEqual(len(verses), 36_000)
        self.assertFalse(any(verse.get("modern") for verse in verses))
        john = next(book for book in books if book["id"] == "john")
        opening = john["chapters"][0]["verses"]
        self.assertEqual([verse["number"] for verse in opening[:5]], [1, 2, 3, 4, 5])
        self.assertTrue(all(verse["ancient"] for verse in opening[:5]))
        self.assertIn("Ἐν ἀρχῇ ἦν ὁ Λόγος", opening[0]["ancient"])

    def test_bible_psalms_preserve_the_restored_readings(self):
        bible = load_json("scripture.json")
        psalms = next(b["chapters"] for t in bible["testaments"] for b in t["books"]
                      if b["id"] == "psalms")
        self.assertEqual(len(psalms), 151)
        for chapter in psalms:
            verses = chapter["verses"]
            self.assertEqual([v["number"] for v in verses], list(range(1, len(verses) + 1)))
        self.assertEqual(len(psalms[117]["verses"]), 176)
        self.assertIn("ἔζησέ με", psalms[117]["verses"][49]["ancient"])
        self.assertIn("ὑπερήφανοι", psalms[117]["verses"][50]["ancient"])
        self.assertIn("ἐπικαλέσομαι", psalms[114]["verses"][7]["ancient"])
        self.assertIn("πιστὸς Κύριος", psalms[143]["verses"][12]["ancient"])
        self.assertTrue(psalms[143]["verses"][13]["ancient"].startswith("ὑποστηρίζει"))

    def test_gerontikon_and_saints_are_bundled(self):
        stories = load_json("pateric-stories.json")["stories"]
        self.assertGreaterEqual(len(stories), 614)
        self.assertTrue(all(story.get("text") and story.get("meaning") for story in stories))

        saints = [
            saint
            for rank in load_json("saints.json")["ranks"]
            for saint in rank["saints"]
        ]
        self.assertGreaterEqual(len(saints), 924)
        self.assertTrue(all(saint.get("bio") for saint in saints))
        self.assertTrue(all((saint.get("apolytikion") or {}).get("textEl") for saint in saints))

    def test_offline_files_are_app_resources(self):
        project = (ROOT / "Klimax.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
        # These catalogues go through the Greek-only packaging phase.
        self.assertIn("$(SRCROOT)/Scripts/package-greek-catalogues.py", project)
        for catalogue in ("prayers.json", "scripture.json", "saints.json"):
            self.assertIn(f'"$(SRCROOT)/Klimax/{catalogue}"', project)
            self.assertIn(f'"$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/{catalogue}"', project)
        resources = [
            "scripture-study.json in Resources",
            "saint-quizzes.json in Resources",
            "PrivacyPolicy.md in Resources",
            "Support.md in Resources",
            "pateric-stories.json in Resources",
            "sunday-offices-2026.json in Resources",
            "typikon-services-2026.json in Resources",
            "chrysostom.el.json in Resources",
            "basil.el.json in Resources",
            "presanctified.el.json in Resources",
        ]
        for resource in resources:
            self.assertIn(resource, project)


if __name__ == "__main__":
    unittest.main()
