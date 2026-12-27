"""Check the iOS targets locally, reporting file names only on failure."""

import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
EMBEDDED_CREDENTIAL = re.compile(
    r'(?:"Bearer\s+|\b(?:let|var)\s+(?:(?:sanity|viewer|access|api)_?)?token'
    r'\b\s*(?::\s*String\??\s*)?=\s*#?")[a-z0-9._~+/=-]{16,}',
    re.IGNORECASE,
)


class ReleaseCredentialsTests(unittest.TestCase):
    def test_no_embedded_bearer_tokens_in_ios_sources(self):
        flagged = [
            str(path.relative_to(ROOT))
            for target in ("Klimax", "Widgets")
            for path in (ROOT / target).rglob("*.swift")
            if EMBEDDED_CREDENTIAL.search(path.read_text(encoding="utf-8"))
        ]
        self.assertEqual(sorted(flagged), [], "Possible hardcoded API credentials")


if __name__ == "__main__":
    unittest.main()
