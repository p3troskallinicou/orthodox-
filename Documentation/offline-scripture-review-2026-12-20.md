# Scripture and offline reading · 20 December 2026

The reader can open both testaments on first launch using the files bundled with Orthodox+. The Bible contains 52 Old Testament books and 27 New Testament books, 1,375 chapters and 36,498 numbered verse entries. The separate study file covers 260 New Testament chapters in 3,458 passages. It has no Old Testament commentary.

An optional editorial refresh runs after the bundled text becomes available. The app compares testament IDs, book IDs, chapter numbers and verse numbers in order after applying known corrections. A refresh with a missing or blank verse, a shifted chapter or a duplicate number cannot replace the packaged edition. Reading, searching and opening the local study material are independent of this request.

## Psalms checked against Apostoliki Diakonia

The following readings were present in the app’s liturgical Psalter. I checked their letters and verse boundaries against the Church of Greece edition and restored them in the Bible reader.

| Psalm | Reader correction |
| --- | --- |
| [43](https://apostoliki-diakonia.gr/bible/psalmoi/?file=24.43) | Restored verse 8. |
| [54](https://apostoliki-diakonia.gr/bible/psalmoi/?file=24.54) | Restored verse 6. |
| [63](https://apostoliki-diakonia.gr/bible/psalmoi/?file=24.63) | Restored verse 3 and aligned the readings on either side in verses 2 and 4. |
| [115](https://apostoliki-diakonia.gr/bible/psalmoi/?file=24.115) | Restored verse 5, aligned verse 4 and completed verse 8. |
| [117](https://apostoliki-diakonia.gr/bible/psalmoi/?file=24.117) | Restored verse 4. |
| [118](https://apostoliki-diakonia.gr/bible/psalmoi/?file=24.118) | Corrected the end of verse 50 and restored verse 51 as a separate reading. |
| [135](https://apostoliki-diakonia.gr/bible/psalmoi/?file=24.135) | Restored verse 23. |
| [144](https://apostoliki-diakonia.gr/bible/psalmoi/?file=24.144) | Grouped 13α with 13 and restored the start of 14. The reader uses integer verse addresses. |

Other books can use discontinuous numbering in Greek editions. Ninety-four Old Testament chapters have a numbering jump or start above one. These are candidates for comparison with the relevant edition. A numbering difference alone does not establish an omission. The count and lookup checks do not certify the text word for word.

## Reproducing the checks

Run `python3 Scripts/test-offline-bible.py --bundle /path/to/Klimax.app` on macOS. The test reads the actual packaged resources and runs the Swift reader with isolated storage and a simulated network failure. Run `node Scripts/test-scripture-study.mjs` for the study ranges and refresh safeguards. Run `python3 -m unittest discover -s tests/offline` for the bundled content and regression checks.
