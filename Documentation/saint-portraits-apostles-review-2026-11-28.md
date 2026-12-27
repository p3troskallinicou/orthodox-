# Apostle portrait additions — 28 November 2026

The user requested individually researched saints, newly illustrated in the existing application style. Internet icons are identity references, not finished application assets. This batch uses the built-in image generation tool, not the paid CLI pipeline.

## Scope and review

Fourteen new illustrations are bundled. All existing portraits are preserved. The Apostles category now has artwork for 31 of its 46 catalog entries; this is **not a completed category**.

Identity review means matching a named traditional iconographic source, including its inscription where legible, role, age, hair, beard, garments, and attributes. It does not establish a historically verified physical likeness. Group records depict both named saints, never one individual presented as the entire group.

The Peter and Paul assets were used only as style references: ochre gold field, complete outlined halo, half-length composition, smooth icon-inspired modeling, restrained garments, and no lettering. The assistant visually compared each generated output with the source and style references. No human approval status has been fabricated in the legacy pipeline.

Full source URLs, retained identity reference files, exact prompts, output paths, and SHA-256 checksums are recorded in `data/saint-portraits/manual-candidates/apostles-2026-11-28/review.json`. Each corresponding `.prompt.txt` contains the exact generation prompt. Sources are retained for identity review only; redistribution rights to source icons are not asserted. Only newly generated artwork is included in the application asset catalog.

## Added entries

- Aquila and Priscilla (`akylaspriskilla`), both figures together.
- Archippus (`archipposapostolos`), youthful and beardless, from the individually named icon on the Philemon group page.
- Herodion (`irodionapostolos`).
- Zacchaeus (`zakchaiosapostolos`).
- Andronicus and Junia (`andronikosioynia`), both figures together.
- Carpus (`karposapostolos`).
- Alphaeus (`alfaiosapostolos`).
- Titus of Crete (`titosapostolos`), episcopal garments; OCA reference.
- Hermione, daughter of Philip (`ermionikori`), medical spoon and medicine case.
- Quadratus of Magnesia (`kodratosapostolos`).
- Ananias of Damascus (`ananiasapostolos`).
- James the Brother of the Lord (`iakovosapostolos_2`), distinct from the other two James entries; OCA reference.
- Philip of the Seventy / Seven Deacons (`filipposapostolos`), distinct from Philip of the Twelve; Greek Orthodox Archdiocese of Canada reference.
- Jason and Sosipater (`iasonassosipatros`), both figures together; OCA reference.

## Remaining identity work — do not generate from guesses

| Entry | Current evidence / next requirement |
| --- | --- |
| `ermisapostolos` | Biography located, but no sufficiently clear individual icon obtained. Distinguish Hermes of Dalmatia from Hermas. |
| `agavosroyfos` | Named images found for Agabus and Rufus, not yet for every member of the four-person entry. |
| `aristarchospoydis` | Three-person thumbnail found, but larger version unavailable; confirm individual inscriptions and facial details before generation. |
| `nathanailapostolos` | Source page itself mixes Nathanael, Simon the Zealot and Bartholomew; one image is inscribed Simon. Identity needs reconciliation rather than silently choosing that image. |
| `akylaspaylos` | Entry names Aquila, Paul, Herodion and Sosion; gallery only supplies Aquila. Sosion remains unresolved. |
| `prochorosnikanor` | Named Prochorus, Nicanor and Timon references found; Parmenas still required. |
| `silassiloyanos` | Only Andronicus obtained for the five-person entry. |
| `apostolosneos` | Small named thumbnail found. This is a later martyr already present in the Apostles category; obtain a clearer identity reference and review classification separately. |
| `thaddaiosapostolos` | OCA confirms Thaddeus of the Seventy is distinct from Jude/Thaddeus of the Twelve; individual image not yet obtained. |
| `markosaristarchos` | Group identification needed; do not automatically reuse the Evangelist Mark image. |
| `stachysapellis` | Thumbnail contains additional figures above the six bishops; inscriptions and exact subject grouping need review. |
| `ermaspatrovas` | Gallery supplies Linus alone, insufficient for the five-person entry. |
| `olympasirodion` | Full five-person iconographic reference still needed. |
| `filimonapostolos` | Philemon and Archippus sources obtained; complete four-person composition also requires Apphia and Onesimus identity references. |
| `sostheniskifas` | Gallery supplies Caesar alone, insufficient for the six-person entry. |

No biography, feast, category order, or existing portrait was changed. Empty or whitespace-only remote/cache icon values now fall back to the bundled portrait.

## Validation

- Debug iPhone 17 simulator build succeeded; installed on the simulator.
- All 14 PNGs decode as 3:4 images, with unique hashes and correct catalog mappings; the same mappings were verified in the built app bundle.
- All pre-existing Apostle PNGs match their Git HEAD bytes. Saint text and non-artwork fields match HEAD.
- `git diff --check` passed.
- End-to-end detail-screen visual QA remains incomplete: selecting a rank or search result in the simulator returned to the Saints category content instead of leaving the expected detail visible. No unrelated navigation redesign was attempted during this artwork task.
