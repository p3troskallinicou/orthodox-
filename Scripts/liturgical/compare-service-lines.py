#!/usr/bin/env python3
"""Compare every reader paragraph to local originals, independently of the importer.

Usage: python3 Scripts/liturgical/compare-service-lines.py SOURCES REPORT.tsv
The report lists differences and missing comparisons. A match ignores accents,
punctuation, whitespace and role labels. It is not ecclesiastical approval.
"""
import argparse
import csv
import json
import re
import unicodedata
from collections import Counter, defaultdict
from functools import lru_cache
from html.parser import HTMLParser
from pathlib import Path

APP = Path(__file__).resolve().parents[2] / 'Klimax'
DATA = APP / 'LiturgicalData'


class GreekColumn(HTMLParser):
    """Read visible text from DCS left cells or a single-language prayer page."""

    def __init__(self, prayer=False):
        super().__init__()
        self.prayer = prayer
        self.cell = self.reading = self.hidden = False
        self.paragraphs = []
        self.words = []

    def boundary(self, tag):
        if self.prayer and tag in ('div', 'p', 'h1', 'h2', 'h3', 'br', 'li'):
            self.flush()

    def handle_starttag(self, tag, attrs):
        self.boundary(tag)
        css = dict(attrs).get('class', '')
        if tag == 'td':
            self.cell = css == 'leftCell'
        if tag in ('script', 'style', 'svg', 'noscript'):
            self.hidden = True
        if tag == 'p' and self.cell:
            self.reading = css not in ('source', 'source0') and not css.startswith('servicesource')

    def handle_data(self, data):
        if not self.hidden and (self.reading or self.prayer):
            self.words.append(data)

    def handle_endtag(self, tag):
        self.boundary(tag)
        if tag in ('script', 'style', 'svg', 'noscript'):
            self.hidden = False
        if tag == 'td':
            self.cell = False
        if tag == 'p' and self.reading:
            self.flush()
            self.reading = False

    def flush(self):
        text = ' '.join(''.join(self.words).split())
        if text:
            text = re.sub(r'^(?:ΙΕΡΕΥΣ|ΔΙΑΚΟΝΟΣ|ΑΝΑΓΝΩΣΤΗΣ|ΧΟΡΟΣ|ΛΑΟΣ|ΚΛΗΡΟΣ|Ἱερεὺς|Ἱερεύς|'
                          r'Διάκονος|Διάκονος|Χορὸς|Χορός|Ἀναγνώστης|Ἀναγνώστης|Λαὸς)(?:[:：] |$)', '', text)
            if text:
                self.paragraphs.append(text)
        self.words.clear()


@lru_cache(None)
def key(text):
    text = re.sub(r'^@(?:[^|]+\||[hmr]:)', '', text)
    text = unicodedata.normalize('NFD', text.lower().replace('µ', 'μ'))
    return re.sub('[^α-ω0-9]', '', text).replace('ς', 'σ')


def compare_psalter(directory, output):
    """Compare consecutive verse text with Apostoliki Diakonia, ?file=24.N."""
    psalms = defaultdict(list)
    book = json.loads((APP / 'prayers.json').read_text())
    prayers = {p['id']: p['body'] for cat in book['categories'] for p in cat['prayers']}
    for k in range(1, 21):
        number = None
        for line in prayers[f'orthodox-prayer-book-psaltirion-{k}']:
            if line.startswith('@h:Ψαλμός '):
                number = int(re.search(r'\d+', line)[0])
            elif not line.startswith('@'):
                psalms[number].append(line)
    if list(psalms) != list(range(1, 152)):
        raise ValueError('Expected Psalms 1–151 in order')

    def letters(text):
        # Footnotes, verse labels and διάψαλμα are editorial features.
        return re.sub(r'\d+', '', key(text)).replace('διαψαλμα', '')

    responses = {key(t) for t in ['Δόξα Πατρὶ καὶ Υἱῷ καὶ Ἁγίῳ Πνεύματι.',
                 'Καὶ νῦν καὶ ἀεὶ καὶ εἰς τοὺς αἰῶνας τῶν αἰώνων. Ἀμήν.',
                 'Ἀλληλούϊα, Ἀλληλούϊα, Ἀλληλούϊα, Δόξα σοι ὁ Θεός. Μετανοίας (γ΄)',
                 'Κύριε, ἐλέησον (γ΄)']}
    matched = 0
    for number, lines in psalms.items():
        page = min(number, 150)  # 151 is printed after 150.
        parser = GreekColumn(prayer=True)
        parser.feed((directory / f'ps{page}.html').read_text(encoding='utf8'))
        parser.close()
        paragraphs = parser.paragraphs
        end = paragraphs.index('Παλαιά Διαθήκη')
        start = max(i for i, t in enumerate(paragraphs[:end]) if t == str(page))
        text = [t for t in paragraphs[start+1:end] if not t.startswith('*')]
        if number == 151:
            original = ' '.join(text[-3:])
        elif number == 71:
            original = ' '.join(text[-2:])  # Colophon is printed separately.
        elif number in (50, 51, 53):
            original = text[0].split(' 2 ')[1] + ' ' + text[1]
        else:
            original = max(text[:-3] if number == 150 else text, key=len)
        original = original.replace('(Μασ. 10 1-18).', '').replace('13α ', '13 ')
        app = ' '.join(re.sub(r'\[Ἄλλη γραφή[^]]+\]', '', t) for t in lines if key(t) not in responses)
        expected, observed = letters(original), letters(app)
        if expected and expected == observed:
            matched += 1
        else:
            pos = next((i for i, (a, b) in enumerate(zip(expected, observed)) if a != b),
                       min(len(expected), len(observed)))
            output.writerow(['psalter', number, 'app', pos, 'letter_difference', observed[pos:pos+24]])
    print(f'Psalter: {matched}/151 consecutive normalized texts match')
    if matched != 151:
        raise ValueError('Check the Psalter comparison report')


def compare(directory, output):
    shared = set()
    undated = Counter()

    @lru_cache(None)
    def source(name):
        path = directory / (name + '.html')
        if not path.is_file():
            return []
        parser = GreekColumn(name.startswith('orthodox-prayer-book-'))
        parser.feed(path.read_text(encoding='utf8'))
        parser.close()
        parser.flush()
        if not parser.paragraphs:
            raise ValueError(f'No readable paragraphs in {path}')
        shared.update(key(t) for t in parser.paragraphs if key(t))
        return parser.paragraphs

    stats = defaultdict(Counter)
    output.writerow(['group', 'service', 'side', 'line', 'finding', 'text'])

    def check(group, name, lines, originals, reverse=True):
        # Never borrow a different date to fill a gap. A missing part
        # disqualifies that comparison, including the ordinary opening.
        counts = stats[group]
        counts['services'] += 1
        if not originals or not all(originals):
            counts['without_source'] += len(lines)
            if group == 'daily':
                undated.update(key(t) for t in lines)
            output.writerow([group, name, 'app', '', 'no_source', len(lines)])
            return
        counts['compared'] += 1
        original = [text for part in originals for text in part]
        stream = ''.join(map(key, original))
        index = 0
        for n, text in enumerate(lines, 1):
            token = key(text)
            if not token:
                finding = 'non_text'
            else:
                pos = stream.find(token, index)
                # A missing response like Amen must not consume the next
                # occurrence hundreds of lines away and hide subsequent matches.
                if pos > index and any(key(t) and key(t) in stream[index:pos]
                                       for t in lines[n:n + 3] if len(key(t)) >= 25):
                    pos = -1
                if pos >= 0:
                    index = pos + len(token)
                    counts['in_order'] += 1
                    continue
                finding = 'order_or_repetition' if token in stream else 'different'
            counts[finding] += 1
            output.writerow([group, name, 'app', n, finding, text])
        if reverse:
            # Include even unmatched source lines. Many of these are page
            # headings, alternate endings, or directions split across offices.
            app = ''.join(map(key, lines))
            for n, text in enumerate(original, 1):
                token = key(text)
                if token and token not in app:
                    counts['source_only'] += 1
                    output.writerow([group, name, 'source', n, 'source_only', text])

    daily = json.loads((DATA / 'sunday-offices-2026.json').read_text())
    for row in daily['entries']:
        for office in ('orthros', 'vespers'):
            item = row[office]
            code = item['source_date'].replace('-', '') + '-' + item['code']
            texts = [source(code)]
            if office == 'orthros' and item['code'].startswith('ma') and texts[0]:
                texts.insert(0, source('matinsordinary'))
            check('daily', row['date'] + '/' + office, [daily['strings'][i] for i in item['body']], texts)

    feast = json.loads((DATA / 'feast-offices.json').read_text())
    for name, item in feast['offices'].items():
        texts = []
        for url in item['sources']:
            match = re.search(r'/s/(\d{4})/(\d\d)/(\d\d)/([^/]+)/gr-en/', url)
            if match:
                texts.append(source(''.join(match.groups()[:3]) + '-' + match[4]))
        if name.endswith('-matins') and texts and key(feast['strings'][item['body'][0]]) == 'αρχητουορθρου':
            texts.insert(0, source('matinsordinary'))
        check('special', name, [feast['strings'][i] for i in item['body']], texts)

    for category in json.loads((APP / 'prayers.json').read_text())['categories']:
        for prayer in category['prayers']:
            name = prayer['id']
            file = {'goarch-vespers-ordinary': 'vespersordinary',
                    'goarch-matins-ordinary': 'matinsordinary'}.get(name, name)
            check('prayer', name, prayer['body'], [source(file)])

    for file in sorted((DATA / 'BaseLiturgies').glob('*.el.json')):
        name = file.name.split('.')[0]
        blocks = [block['text_el'] for section in json.loads(file.read_text())['sections']
                  for block in section['blocks']]
        if name == 'basil':
            original = source(name)
        else:
            original = [page.read_text() for page in sorted((directory / name).glob('*.txt'))]
        check('liturgy', name, blocks, [original], reverse=False)
    if (directory / "ps1.html").exists():
        compare_psalter(directory, output)
    # Repeated prayers can be compared as text. This cannot validate their
    # placement on an unavailable date. Keep the two counts separate.
    if undated:
        found = sum(count for text, count in undated.items() if text in shared)
        print(f'Undated textual parallels only: {found}/{sum(undated.values())} daily paragraphs')
    for group, counts in stats.items():
        print(group, dict(counts))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('report', type=Path)
    args = parser.parse_args()
    with args.report.open('w', encoding='utf-8', newline='') as report:
        compare(args.sources, csv.writer(report, delimiter='\t'))
