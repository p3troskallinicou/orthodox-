"""Offline checks for the Greek services and their place in the calendar."""
import json
import re
import unicodedata
import unittest
from pathlib import Path

APP = Path(__file__).resolve().parents[2] / "Klimax"
DATA = APP / "LiturgicalData"


def folded(text):
    return "".join(c for c in unicodedata.normalize("NFD", text)
                   if not unicodedata.combining(c)).casefold()


def body(book, office):
    indices = office["body"]
    if not indices or not all(0 <= i < len(book["strings"]) for i in indices):
        raise AssertionError("Invalid paragraph index")
    return folded("\n".join(book["strings"][i] for i in indices))


class FeastOffices(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.book = json.loads((DATA / "feast-offices.json").read_text())
        cls.offices = cls.book["offices"]
        cls.daily = json.loads((DATA / "sunday-offices-2026.json").read_text())
        cls.days = {r["date"]: r for r in cls.daily["entries"]}
        cls.schedule = {r["date"]: r for r in json.loads(
            (DATA / "typikon-services-2026.json").read_text())["entries"]}

    def feast(self, key):
        return body(self.book, self.offices[key])

    def daily_text(self, day, kind="orthros"):
        return body(self.daily, self.days["2026-" + day][kind])

    def test_priest_cues_belong_to_spoken_prayers(self):
        prayers = json.loads((APP / "prayers.json").read_text())
        def check(item, pool=None):
            quiet = False
            for pos, voice in sorted(item.get("priestVoices", {}).items(), key=lambda p: int(p[0])):
                index = int(pos)
                self.assertTrue(0 <= index < len(item["body"]))
                line = item["body"][index]
                if pool is not None:
                    line = pool[line]
                self.assertIn(voice, ("silent", "aloud"))
                self.assertFalse(line.startswith(("@h:", "@m:", "@link:")))
                if line.startswith("@s:"):
                    self.assertTrue(line.startswith("@s:Ἱερεύς|"))
                if voice == "aloud":
                    self.assertTrue(quiet, line[:40])
                quiet = voice == "silent"
        for item in self.offices.values():
            check(item, self.book["strings"])
        for day in self.days.values():
            for kind in ("orthros", "vespers"):
                check(day[kind], self.daily["strings"])
        for category in prayers["categories"]:
            for prayer in category["prayers"]:
                check(prayer)

    def test_voice_transitions_in_calendar_and_library(self):
        for service in (self.offices["holy-thursday"], self.offices["presanctified-0"],
                        self.days["2026-12-20"]["vespers"], self.days["2026-04-11"]["orthros"]):
            self.assertEqual(set(service["priestVoices"].values()), {"silent", "aloud"})
        prayers = json.loads((APP / "prayers.json").read_text())
        epitaphios = next(p for c in prayers["categories"] for p in c["prayers"]
                          if p["id"].endswith("megali-paraskevi-epitafios"))
        self.assertEqual(epitaphios["priestVoices"], self.days["2026-04-11"]["orthros"]["priestVoices"])
        self.assertEqual([folded(epitaphios["body"][int(i)])[:9] for i in epitaphios["priestVoices"]],
                         ["κυριε αγι", "σον γαρ ε"])

    def test_supplement_has_sources_and_only_greek_text(self):
        for key, item in self.offices.items():
            with self.subTest(office=key):
                text = self.feast(key)
                self.assertGreater(len(text), 1000)
                self.assertNotRegex(text, r"[a-z]{4}|<[^>]+>")
                self.assertTrue(item["sources"])
                for url in item["sources"]:
                    if key == "october-doxology":
                        self.assertEqual(url, "https://psaltiri.gr/media.php?file=4568&download=1#page=272")
                        continue
                    self.assertTrue(url.startswith("https://digitalchantstand.goarch.org/goa/dcs/h/s/"))
                if item.get("libraryTitle"):
                    self.assertNotRegex(text, r"202[67]")
                else:
                    self.assertIn(key[:10].replace("-", "/"), item["sources"][0])

    def test_anticipated_matins(self):
        for day in range(6, 12):
            self.assertEqual(self.days[f"2026-04-{day:02}"]["orthros"]["source_date"],
                             f"2026-04-{day-1:02}")
        self.assertNotIn("του μηναιου", self.daily_text("04-05"))
        self.assertIn("27:62", self.daily_text("04-11"))
        self.assertNotIn("27:63", self.daily_text("04-11"))
        for text in [self.daily_text("04-09", "vespers"), self.feast("holy-thursday")]:
            self.assertIn("26:40–27:5", text)
            self.assertEqual(text.count("απηγξατο"), 1)
        for text in [self.daily_text("04-11", "vespers"), self.feast("holy-saturday")]:
            self.assertIn("28:1", text)

    def test_paschal_openings_and_pentecost(self):
        for day in [f"04-{n}" for n in range(12, 19)] + ["05-20"]:
            self.assertNotIn("εξαψαλμοσ", self.daily_text(day))
        for day in [f"05-0{n}" for n in range(2, 9)] + ["06-09"]:
            text = self.feast("2027-" + day + "-matins")
            self.assertNotIn("εξαψαλμοσ", text)
            self.assertIn("χριστοσ ανεστη", text)
        for text in [self.daily_text("05-31", "vespers"), self.feast("kneeling")]:
            self.assertIn("γονυκλισ", text)

    def test_blessing_position(self):
        for text in [self.daily_text("01-06"), self.feast("2027-01-06-matins")]:
            self.assertNotIn("του μεγαλου αγιασμου", text)
        for text in [self.daily_text("01-05", "vespers"), self.feast("2027-01-05-vesperal"),
                     self.feast("2027-01-06-liturgy"), self.feast("lights-water")]:
            self.assertEqual(text.count("του μεγαλου αγιασμου"), 1)

    def test_doxologies_follow_the_liturgy_once(self):
        for date, key in [("01-01", "new-year"), ("03-25", "march")]:
            self.assertNotIn("@h:δοξολογια", self.feast("2027-" + date + "-liturgy"))
            self.assertIn("@h:δοξολογια", self.feast(key + "-doxology"))
        text = self.feast("october-doxology")
        self.assertIn("την ευσημον ταυτην ημεραν", text)
        self.assertIn("τω κυριω τησ ζωησ και του θανατου", text)

    def test_dormition_fast(self):
        for day in range(1, 15):
            text = self.daily_text(f"08-{day:02}", "vespers")
            self.assertEqual("των λυπηρων επαγωγαι" in text, day in [2, 4, 6, 9, 11, 13])
            self.assertEqual("πολλοισ συνεχομενοσ" in text, day in [3, 7, 10, 12])

    def test_lent(self):
        for day in [1, 8, 15, 22, 29]:
            self.assertEqual(self.schedule[f"2026-03-{day:02}"]["liturgy_kind"], "basil")
        self.assertEqual({k for k, v in self.schedule.items() if v.get("liturgy_kind") == "presanctified"},
                         {k for k, v in self.days.items() if v["vespers"]["code"] == "pl1"})
        self.assertFalse(self.schedule["2026-04-10"]["divine_liturgy"])
        for date in ["03-21", "03-28", "04-04", "04-11", "04-18"]:
            self.assertIn("επι σοι χαιρει", self.feast("2027-" + date + "-liturgy"))

    def test_greek_holy_week(self):
        prayers = json.loads((APP / "prayers.json").read_text())
        holy_week = next(c for c in prayers["categories"] if c["id"] == "megali-evdomada")
        for prayer in holy_week["prayers"]:
            self.assertFalse(any(re.search("[A-Za-z]{4}", line) for line in prayer["body"]), prayer["id"])

    def test_holy_week_headings_match_the_readings(self):
        categories = json.loads((APP / "prayers.json").read_text())["categories"]
        week = next(c for c in categories if c["id"] == "megali-evdomada")
        offices = {p["id"].removeprefix("orthodox-prayer-book-"): p["body"] for p in week["prayers"]}

        def lines(book, office):
            return [book["strings"][i] for i in office["body"]]

        def matins(day):
            return lines(self.daily, self.days["2026-04-" + day]["orthros"])

        for text in (offices["megali-pempti"], matins("10")):
            antiphons = [(i, line.split()[1].rstrip("ʹʹ.")) for i, line in enumerate(text)
                         if folded(line).startswith("@h:αντιφωνον ")]
            self.assertEqual([n for _, n in antiphons], "Α Β Γ Δ Ε Ϛ Ζ Η Θ Ι ΙΑ ΙΒ ΙΓ ΙΔ ΙΕ".split())
            self.assertIn("σημερον κρεμαται", folded(text[antiphons[-1][0] + 2]))

        for text in (offices["megali-tetarti"], offices["megali-paraskevi-ores"],
                     matins("09"), lines(self.book, self.offices["hours-3"])):
            i, = [i for i, line in enumerate(text) if "Ιερ. ΙΑ" in line]
            self.assertEqual(text[i][3:].replace("ʹ", "ʹ"), "Ιερ. ΙΑʹ, 18 – 23, ΙΒʹ, 1 – 5, 9 – 11, 14 – 15")
            self.assertTrue(folded(text[i+1]).startswith("κυριε, γνωρισον μοι"))
            self.assertIn("εκαστον εισ την γην αυτου", folded(text[i+1]))

        self.assertEqual(offices["megali-paraskevi-epitafios"], matins("11"))
        ep = matins("11")
        i = ep.index("@r:Αʹ Κορ. 5:6 – 8, Γαλ. 3:13 – 14")
        self.assertIn("μικρα ζυμη", folded(ep[i+1]))
        self.assertIn("χριστοσ ημασ εξηγορασεν", folded(ep[i+1]))

    def test_vesperal_liturgies_do_not_repeat_petitions(self):
        for date in ["01-05", "04-09", "04-11", "12-24"]:
            text = self.daily_text(date, "vespers")
            self.assertEqual(text.count("αγγελον ειρηνησ"), 1, date)
            self.assertIn("την ενοτητα τησ πιστεωσ", text)
            self.assertIn("ηνυσται και τετελεσται", text)

    def test_memorial_is_not_an_automatic_part_of_pascha(self):
        for name in ["holy-thursday", "holy-saturday", "paschal-liturgy", "nativity-liturgy",
                     "nativity-vesperal", "2027-01-06-liturgy", "2027-03-25-liturgy",
                     "2027-04-24-liturgy", "2027-05-09-liturgy", "2027-06-20-liturgy"]:
            self.assertNotIn("@h:το μνημοσυνον", self.feast(name), name)
        for name in ["2027-03-06-liturgy", "2027-06-19-liturgy"]:
            self.assertIn("@h:το μνημοσυνον", self.feast(name))

    def test_prayer_at_the_skeuophylakion(self):
        for name, opening in [('basil', 'ηνυσται και τετελεσται'),
                              ('chrysostom', 'το πληρωμα του νομου')]:
            service = json.loads((DATA / 'BaseLiturgies' / (name + '.el.json')).read_text())
            section = service['sections'][-1]
            prayer = next(b['text_el'] for b in section['blocks']
                          if b['id'] == 'thanksgiving-dismissal-block-10')
            self.assertTrue(folded(prayer).startswith(opening))
            self.assertIn(prayer, section['text_el'])
            if name == 'basil':
                self.assertIn(folded(prayer), self.feast("holy-thursday"))

    def test_psalm_numbers_and_text(self):
        prayers = json.loads((APP / 'prayers.json').read_text())
        psalter = next(c for c in prayers['categories'] if c['id'] == 'psaltirion')
        lines = [s for p in psalter['prayers'] for s in p['body']]
        headings = [s for s in lines if s.startswith('@h:Ψαλμός ')]
        units = ['', 'Α', 'Β', 'Γ', 'Δ', 'Ε', 'ΣΤ', 'Ζ', 'Η', 'Θ']
        tens = ['', 'Ι', 'Κ', 'Λ', 'Μ', 'Ν', 'Ξ', 'Ο', 'Π', 'Ϟ']
        self.assertEqual(len(headings), 151)
        for i, heading in enumerate(headings[:150], 1):
            numeral = 'Ρ' * (i // 100) + tens[i // 10 % 10] + units[i % 10]
            self.assertRegex(heading, rf"^@h:Ψαλμός {numeral}'? {i}\b")
        text = folded('\n'.join(lines))
        self.assertEqual(text.count('πιστοσ κυριοσ εν πασι τοισ λογοισ αυτου'), 1)
        self.assertIn('απο βελουσ πετομενου ημερασ', text)

    def test_every_reader_paragraph(self):
        lines = self.daily['strings'] + self.book['strings']
        prayers = json.loads((APP / 'prayers.json').read_text())
        for category in prayers['categories']:
            for prayer in category['prayers']:
                lines.extend(prayer['body'])
        for path in (DATA / 'BaseLiturgies').glob('*.el.json'):
            doc = json.loads(path.read_text())
            lines.extend(b['text_el'] for section in doc['sections'] for b in section['blocks'])
        for line in lines:
            visible = re.sub(r'^@(?:[shmr]:|link:[^|]+\|)|\{\{[A-Z_]+\}\}', '', line)
            self.assertNotRegex(visible, r'[a-zA-Z±�~¨]|Ἁμ[ήή]ν|Δογολογ|0καὶ|\(Μασ\.$')
            self.assertEqual(visible.count('('), visible.count(')'), visible[:80])
            self.assertEqual(visible.count('['), visible.count(']'), visible[:80])
