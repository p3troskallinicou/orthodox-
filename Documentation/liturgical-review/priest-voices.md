# Priest's voice in the service reader

The reader marks the beginning of a quiet prayer and the return to audible
speech. Ordinary proclamations need no label. A response by the choir or
deacon can occur between the two parts. Directions are separate from the
searchable text.

## Sources and scope

The Greek column of the Greek Orthodox Archdiocese of America's Digital
Chant Stand distinguishes χαμηλοφώνως or μυστικῶς from ἐκφώνως.
Examples include the [Chrysostom liturgy](https://digitalchantstand.goarch.org/goa/dcs/h/s/2026/12/20/li/gr-en/index.html),
[Basil's anaphora](https://digitalchantstand.goarch.org/goa/dcs/p/s/2026/12/24/vl/gr-en/se.m12.d25.vl.pdf#page=25)
and the [Presanctified liturgy](https://digitalchantstand.goarch.org/goa/dcs/h/s/2027/03/19/pl1/gr-en/index.html).
The two base editions that repeated Πάντοτε now place it once after the
quiet Εὐλογητὸς ὁ Θεὸς ἡμῶν. The Chrysostom text includes the quiet introduction
to Πίετε. The Presanctified text separates the ends of prayers from their
proclamations, including Καὶ καταξίωσον previously embedded in the choir line.

In the prayer book the Holy Week cues follow the prayers before Σὸν γάρ
and Εἴη τὸ κράτος, as in [evening Matins](https://digitalchantstand.goarch.org/goa/dcs/h/s/2027/04/29/em/gr-en/index.html)
and [Friday Vespers](https://digitalchantstand.goarch.org/goa/dcs/h/s/2027/04/30/ve/gr-en/index.html).
The ordinary Matins prayers have one opening cue. In Baptism the return to
the public dialogue is at the first Μέγας εἶ following the inaudible prayer.

## Reproduction

Run `node Scripts/liturgical/build-feast-offices.mjs SOURCE_DIRECTORY`
with the dated originals described in the calendar audit. The importer
uses directions attached to the priest's role, never words in the hymn.
It records zero-based paragraph positions in each office, so reusing
a string elsewhere does not transfer its cue. Where an older daily original
is unavailable, both adjacent paragraphs must match a documented pair for
the same office code after Unicode and apostrophe normalization.
The Epitaphios entry reuses the prayer book text and cues together.

These are reading aids. The existing editorial review status remains in
force. Absence of a cue does not certify a particular delivery or local usage.
