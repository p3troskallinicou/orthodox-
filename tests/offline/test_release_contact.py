"""Keep the two offline documents usable on a first, disconnected launch."""

import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
MAILBOX = "orthodoxplusapp@gmail.com"


class ReleaseContactTests(unittest.TestCase):
    def test_offline_contact(self):
        for document in ("Support", "PrivacyPolicy"):
            with self.subTest(document=document):
                text = (ROOT / "Klimax" / f"{document}.md").read_text(encoding="utf-8")
                paragraphs = [p.strip() for p in text.split("\n\n")]
                self.assertEqual(paragraphs.count(f"[{MAILBOX}](mailto:{MAILBOX})"), 1)
                self.assertEqual(re.findall(r"mailto:([^)]+)", text), [MAILBOX])
                # The policy discloses the host of the public pages. Contact
                # must still work by email, without a GitHub account or issue.
                for paragraph in paragraphs:
                    if "github" not in paragraph.lower():
                        continue
                    self.assertEqual(document, "PrivacyPolicy")
                    self.assertIn("GitHub Pages", paragraph)
                    self.assertNotIn("mailto:", paragraph)
                    self.assertNotIn("/issues", paragraph.lower())
                    for url in re.findall(r"\]\(([^)]+)\)", paragraph):
                        self.assertTrue(url.startswith("https://docs.github.com/"), url)

    def test_video_consent_and_data_controls_are_documented(self):
        policy = (ROOT / "Klimax" / "PrivacyPolicy.md").read_text(encoding="utf-8")
        for link in ("https://policies.google.com/privacy", "https://www.youtube.com/t/terms"):
            self.assertIn(link, policy)
        self.assertIn("ανακαλέσεις", policy)
        self.assertIn("διαγραφή", policy)
        self.assertIn("Gmail", policy)


if __name__ == "__main__":
    unittest.main()
