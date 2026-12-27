"""Render only the two public Orthodox+ documents from the offline Greek and English copies."""

from html import escape
from pathlib import Path
import argparse
import re

SOURCE = Path(__file__).resolve().parents[1] / "Klimax"
EMAIL = "orthodoxplusapp@gmail.com"
PAGES = {
    "Support": ("index.html", "Υποστήριξη", "Support", "today athos logos prayer you contact"),
    "PrivacyPolicy": ("privacy/index.html", "Πολιτική απορρήτου", "Privacy Policy",
                      "device permissions audio video support protection deletion rights"),
}

STYLE = """
:root{color-scheme:light dark;--bg:#fcfaf7;--ink:#29221b;--accent:#560e26;--soft:#705e4b;--line:#ded3c6;--tint:#f3ede7}
@media(prefers-color-scheme:dark){:root{--bg:#1c1918;--ink:#fbf5e8;--accent:#f8c2bc;--soft:#cebba7;--line:#49433d;--tint:#2b2624}}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);font:1.04rem/1.7 system-ui,-apple-system,sans-serif;overflow-wrap:anywhere}
article{width:min(100% - 2.5rem,46rem);margin:auto;scroll-margin-top:1rem}
header,footer{display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:.8rem;padding:1.35rem 0;border-bottom:1px solid var(--line)}
header strong{font-size:1.52rem;letter-spacing:-.045em}
footer{border-top:1px solid var(--line);border-bottom:0;margin-top:2.5rem;padding-bottom:3rem}
a{color:var(--accent);text-decoration-thickness:1px;text-underline-offset:.22em}
a:focus-visible,summary:focus-visible{outline:3px solid var(--accent);outline-offset:3px}
.lang{display:flex;background:var(--tint);border-radius:2em;padding:.22em;max-width:100%;font-size:.94rem}
.lang a{padding:.55em .95em;display:inline-block;text-decoration:none;border-radius:2em;font-weight:620}
.lang a[aria-current]{background:var(--accent);color:var(--bg)}
h1,h2{font-family:Georgia,serif;line-height:1.21;text-wrap:balance}
h1{font-size:clamp(2.05rem,7vw,3.55rem);margin:2.1rem 0 1rem;letter-spacing:-.025em}
h2{font-size:1.55rem;margin:2.3rem 0 .7rem;scroll-margin-top:1.25rem}
p{margin:.7em 0 1em}
.stamp,footer{color:var(--soft);font-size:.94rem}
a[href^="mailto:"]{font-weight:650;max-width:100%}
nav{display:flex;flex-wrap:wrap;gap:.48rem;margin:1.4rem 0 2rem}
nav a{font-weight:540;font-size:.94rem;text-decoration:none;border:1px solid var(--line);border-radius:1.4rem;padding:.49rem .9rem}
nav a:hover,.lang a:hover,summary:hover{background:var(--tint);color:var(--accent)}
details{border-bottom:1px solid var(--line)}
summary{display:flex;align-items:center;justify-content:space-between;gap:1rem;list-style:none;cursor:pointer;font-weight:600;line-height:1.42;padding:1.1rem 0}
summary::-webkit-details-marker{display:none}
summary::after{content:"+";font-size:1.35rem;color:var(--accent);line-height:1}
details[open] summary::after{content:"−"}
details[open] summary{color:var(--accent)}
details p{margin:.12rem 0 1.25rem}
@media(max-width:360px){header{justify-content:center}.lang a{padding-inline:.7em}}
/* Anchor links work without scripts, storage or cookies. Older browsers show both copies. */
@supports selector(body:has(:target)){
 #en{display:none}
 body:has(#en:target,#en :target) #el{display:none}
 body:has(#en:target,#en :target) #en{display:block}
}
@media print{nav,.lang,footer{display:none}details>p{display:block}h2{break-after:avoid}}
"""


def inline(text):
    def anchor(match):
        return '<a href="' + match[2] + '">' + match[1] + '</a>'
    return re.sub(r'\[([^\]]+)\]\((https://[^)]+|mailto:[^)]+)\)', anchor, escape(text))


def render(page, lang):
    en = lang == "en"
    support = page == "Support"
    other = "PrivacyPolicy" if support else "Support"
    other_url = ("privacy/" if support else "../") + "#" + lang
    other_link = f'<a href="{other_url}">{PAGES[other][1 + en]}</a>'
    file = SOURCE / (page + ("-en" if en else "") + ".md")
    title = PAGES[page][1 + en]
    blocks = file.read_text(encoding="utf-8").strip().split("\n\n")
    if blocks[0] != "# Orthodox+ · " + title:
        raise ValueError(file)
    sections = [b[3:] for b in blocks if b.startswith("## ")]
    keys = PAGES[page][3].split()
    if len(sections) != len(keys) or len(set(sections)) != len(keys):
        raise ValueError(f"Check the section links for {file}")
    ids = {label: ("en-" if en else "") + key for label, key in zip(sections, keys)}
    switcher = []
    for code, label in (("el", "Ελληνικά"), ("en", "English")):
        selected = ' aria-current="true"' if code == lang else ''
        switcher.append(f'<a lang="{code}" href="#{code}"{selected}>{label}</a>')
    html = [f'<article id="{lang}" lang="{lang}" tabindex="-1">',
            '<header><strong>Orthodox+</strong><div class="lang">' + ''.join(switcher) + '</div></header>',
            f'<h1>{title}</h1>']
    if support:
        html.append(f'<p><a href="mailto:{EMAIL}">{EMAIL}</a> &nbsp;·&nbsp; {other_link}</p>')
    faq = False
    for i, block in enumerate(blocks[1:], 1):
        if block.startswith("## "):
            html.append(f'<h2 id="{ids[block[3:]]}">{escape(block[3:])}</h2>')
        elif block.startswith("### "):
            if faq or not support:
                raise ValueError(block)
            html.append(f'<details><summary>{escape(block[4:])}</summary>')
            faq = True
        else:
            cls = ' class="stamp"' if not support and i == 1 else ''
            html.append(f'<p{cls}>{inline(block)}</p>')
            if faq:
                html.append('</details>')
                faq = False
        if i == (1 if support else 4):
            label = "Sections" if en else "Ενότητες"
            html.append(f'<nav aria-label="{label}">' + "".join(
                f'<a href="#{id_}">{escape(section)}</a>' for section, id_ in ids.items()) + '</nav>')
    top = "Back to top" if en else "Αρχή σελίδας"
    html.append(f'<footer>{other_link}<a href="#{lang}">{top} ↑</a></footer></article>')
    doc = "\n".join(html)
    if faq or '](' in doc or 'mailto:' + EMAIL not in doc or (support and doc.count('<details>') != 32):
        raise ValueError(f"Check links or answers in {file}")
    return doc


def build(page):
    _, el, en, _ = PAGES[page]
    return (f'<!doctype html>\n<html lang="el"><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<meta name="referrer" content="no-referrer">'
            '<meta http-equiv="Content-Security-Policy" content="default-src \'none\'; style-src \'unsafe-inline\'; base-uri \'none\'; form-action \'none\'">'
            f'<title>{el} · {en} | Orthodox+</title><style>{STYLE}</style></head>\n<body><main>\n'
            + render(page, "el") + "\n" + render(page, "en") + "\n</main></body></html>\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path, help="Path to the separate public pages checkout")
    parser.add_argument("--check", action="store_true", help="Check parity without writing")
    args = parser.parse_args()
    for name, (path, *_) in PAGES.items():
        output = args.destination / path
        site = build(name)
        if args.check:
            if output.read_text(encoding="utf-8") != site:
                raise SystemExit(f"Page differs from offline documents: {path}")
        else:
            output.parent.mkdir(exist_ok=True, parents=True)
            output.write_text(site, encoding="utf-8")
        print(path, "EL + EN")
