import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';

const resource = 'Klimax/scripture-study.json';
const studies = JSON.parse(fs.readFileSync(resource, 'utf8'));
const bible = JSON.parse(fs.readFileSync('Klimax/scripture.json', 'utf8'));
const books = bible.testaments.flatMap(t => t.books);
const keys = new Set();
const emptyVerses = [];
const commentaryRefs = new Map([
  ['mark', /^Θεοφύλακτος Αχρίδος, Στο κατά Μάρκον, Μάρκ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['luke', /^Θεοφύλακτος Αχρίδος, Στο κατά Λουκάν, Λουκ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['acts', /^Ιωάννης Χρυσόστομος, Στις Πράξεις των Αποστόλων, Ομιλία ([1-9]\d*), Πράξ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['romans', /^Ιωάννης Χρυσόστομος, Στην προς Ρωμαίους, Ομιλία ([1-9]\d*), Ρωμ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['1cor', /^Ιωάννης Χρυσόστομος, Στην Α΄ προς Κορινθίους, Ομιλία ([1-9]\d*), Α΄ Κορ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['2cor', /^Ιωάννης Χρυσόστομος, Στη Β΄ προς Κορινθίους, Ομιλία ([1-9]\d*), Β΄ Κορ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['galatians', /^Ιωάννης Χρυσόστομος, Στην προς Γαλάτας, Γαλ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['ephesians', /^Ιωάννης Χρυσόστομος, Στην προς Εφεσίους, Ομιλία ([1-9]\d*), Εφ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['philippians', /^Ιωάννης Χρυσόστομος, Στην προς Φιλιππησίους, Ομιλία ([1-9]\d*), Φιλ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['colossians', /^Ιωάννης Χρυσόστομος, Στην προς Κολοσσαείς, Ομιλία ([1-9]\d*), Κολ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['1thess', /^Ιωάννης Χρυσόστομος, Στην Α΄ προς Θεσσαλονικείς, Ομιλία ([1-9]\d*), Α΄ Θεσ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['2thess', /^Ιωάννης Χρυσόστομος, Στη Β΄ προς Θεσσαλονικείς, Ομιλία ([1-9]\d*), Β΄ Θεσ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['1tim', /^Ιωάννης Χρυσόστομος, Στην Α΄ προς Τιμόθεον, Ομιλία ([1-9]\d*), Α΄ Τιμ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['2tim', /^Ιωάννης Χρυσόστομος, Στη Β΄ προς Τιμόθεον, Ομιλία ([1-9]\d*), Β΄ Τιμ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['titus', /^Ιωάννης Χρυσόστομος, Στην προς Τίτον, Ομιλία ([1-9]\d*), Τίτ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['philemon', /^Ιωάννης Χρυσόστομος, Στην προς Φιλήμονα, Ομιλία ([1-9]\d*), Φιλήμ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['hebrews', /^Ιωάννης Χρυσόστομος, Στην προς Εβραίους, Ομιλία ([1-9]\d*), Εβρ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['james', /^Νικόδημος ο Αγιορείτης, Ερμηνεία στις Καθολικές Επιστολές, Ιακ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['1peter', /^Νικόδημος ο Αγιορείτης, Ερμηνεία στις Καθολικές Επιστολές, Α΄ Πέτρ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['2peter', /^Νικόδημος ο Αγιορείτης, Ερμηνεία στις Καθολικές Επιστολές, Β΄ Πέτρ\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['1john', /^Νικόδημος ο Αγιορείτης, Ερμηνεία στις Καθολικές Επιστολές, Α΄ Ιω\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['2john', /^Νικόδημος ο Αγιορείτης, Ερμηνεία στις Καθολικές Επιστολές, Β΄ Ιω\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['3john', /^Νικόδημος ο Αγιορείτης, Ερμηνεία στις Καθολικές Επιστολές, Γ΄ Ιω\. (\d+),(\d+)(?:–(\d+))?$/u],
  ['jude', /^Νικόδημος ο Αγιορείτης, Ερμηνεία στις Καθολικές Επιστολές, Ιούδα (\d+),(\d+)(?:–(\d+))?$/u],
  ['revelation', /^Ανδρέας Καισαρείας, Ερμηνεία στην Αποκάλυψη, Αποκ\. (\d+),(\d+)(?:–(\d+))?$/u],
]);
// First verse commented on in each homily, including recapitulations.
const actsHomilyStarts = [
  [1, 1], [1, 6], [1, 12], [2, 1], [2, 14], [2, 22], [2, 37],
  [3, 1], [3, 12], [4, 1], [4, 23], [5, 1], [5, 17], [5, 34],
  [6, 8], [7, 6], [7, 35], [7, 54], [8, 26],
  [9, 10], [9, 26], [10, 1], [10, 23], [10, 44], [11, 19], [12, 1],
  [12, 18], [13, 4], [13, 16], [13, 42], [14, 14], [15, 1],
  // Homily 33 opens at 15:13 but explicitly returns to 15:12.
  [15, 12], [15, 35], [16, 13], [16, 25],
  [17, 1], [17, 16], [17, 32], [18, 18], [19, 8], [19, 21],
  [20, 1], [20, 17], [20, 32], [21, 18], [21, 39], [22, 17],
  [23, 6], [23, 31], [24, 22], [25, 23], [26, 30],
  // Homily 53 quotes 28:1 at the end. The first words of Homily 54 are from 28:2.
  [28, 2], [28, 17],
];
const homilyStarts = new Map([
  ['acts', actsHomilyStarts],
  ['romans', [
    [1, 1], [1, 8], [1, 18], [1, 26], [1, 28], [2, 17], [3, 9], [4, 1],
    [4, 23], [5, 12], [6, 5], [6, 19], [7, 14], [8, 12], [8, 28], [9, 1],
    [10, 1], [10, 14], [11, 7], [12, 1], [12, 4], [12, 14], [13, 1], [13, 11],
    // The reader places the doxology at 14:24–26, the opening of Homily 27.
    [14, 1], [14, 14], [14, 24], [15, 8], [15, 14], [15, 25],
    // 16:5 is split. Homily 30 covers the house church, 31 begins with Epaenetus.
    [16, 5, true], [16, 17],
  ]],
  ['1cor', [
    [1, 1], [1, 4], [1, 10], [1, 18], [1, 26], [2, 1], [2, 6],
    // 3:18 and 4:10 bridge two successive homilies.
    [3, 1], [3, 12], [3, 18, true], [4, 3], [4, 6], [4, 10, true], [4, 17],
    [5, 1], [5, 9], [6, 12], [6, 15], [7, 1], [8, 1], [9, 1],
    [9, 13], [9, 24], [10, 13], [10, 25], [11, 2], [11, 17], [11, 28],
    [12, 1], [12, 12], [12, 21], [12, 27], [13, 4], [13, 8, true],
    [14, 1], [14, 20], [14, 34], [15, 1], [15, 11, true], [15, 29],
    [15, 35], [15, 47], [16, 1], [16, 10],
  ]],
  ['2cor', [
    [1, 1], [1, 6], [1, 12], [1, 23], [2, 12], [3, 1], [3, 7], [4, 1],
    [4, 8], [5, 1], [5, 11], [6, 1], [6, 11], [7, 2], [7, 8], [7, 13, true],
    [8, 7], [8, 16], [9, 1], [9, 10], [10, 1],
    [10, 7], [11, 1], [11, 13], [11, 21, true], [12, 1], [12, 11],
    [12, 16], [13, 1], [13, 10],
  ]],
  ['ephesians', [
    [1, 1], [1, 11], [1, 15], [2, 1], [2, 11], [2, 17], [3, 8],
    // Homilies 9, 11 and 13 each revisit the preceding homily's opening passage.
    [4, 1], [4, 1, true, 2], [4, 4], [4, 4, true, 5],
    [4, 17], [4, 17, true, 18], [4, 25], [4, 31], [4, 31, true],
    [4, 32, true], [5, 5], [5, 15], [5, 22],
    [6, 1], [6, 5], [6, 14], [6, 14, true],
  ]],
  ['philippians', [
    // Homilies 3 and 4 revisit the end of the preceding homily.
    [1, 1], [1, 8], [1, 18, true, 19], [1, 22, true, 24],
    [2, 1], [2, 5], [2, 5, true, 8], [2, 12], [2, 19],
    [3, 1], [3, 7, true], [3, 13], [3, 18], [4, 4], [4, 10],
  ]],
  ['colossians', [
    // Homily 2 quotes 1:15 but explicitly defers its interpretation to Homily 3.
    [1, 1], [1, 9], [1, 15], [1, 21], [1, 26], [2, 6], [2, 16],
    [3, 5], [3, 16], [3, 18], [4, 5], [4, 12],
  ]],
  ['1thess', [
    [1, 1], [1, 8], [2, 9], [3, 5], [4, 1], [4, 9],
    // Homilies 7 and 8 each revisit the preceding homily's final verse.
    [4, 13, true], [4, 15, true], [5, 1], [5, 12], [5, 19],
  ]],
  ['2thess', [
    // Homily 1 introduces the letter. Verse-by-verse commentary begins in Homily 2.
    [0, 0], [1, 1], [1, 9], [2, 6], [3, 3],
  ]],
  ['1tim', [
    [1, 1], [1, 5], [1, 12], [1, 15], [1, 18],
    // Homily 7 revisits 2:2–4. Homily 9 ends with the opening words of 3:1.
    [2, 1], [2, 2, true, 4], [2, 8], [2, 11], [3, 1, true], [3, 8],
    // The opening of Homily 17 is numbered 6:3 in both Greek editions.
    [4, 1], [4, 11], [5, 8], [5, 11], [5, 21], [6, 3], [6, 13],
  ]],
  ['2tim', [
    [1, 1], [1, 8], [1, 13], [2, 1], [2, 11], [2, 20],
    // Homily 8 revisits the opening passage of Homily 7 (3:1–7).
    [3, 1], [3, 1, true, 7], [3, 16], [4, 9],
  ]],
  ['titus', [
    // Homily 3 includes 2:1. Homily 5 closes with the opening words of 3:8.
    [1, 1], [1, 5], [1, 12], [2, 2], [2, 11], [3, 8, true],
  ]],
  ['philemon', [[1, 1], [1, 4], [1, 17]]],
  ['hebrews', [
    // Homilies 1 and 2 both discuss 1:3–4.
    [1, 1], [1, 3, true, 4], [1, 6], [2, 5], [2, 16], [3, 7], [4, 11],
    [5, 1], [6, 1], [6, 7], [6, 13], [7, 1], [7, 11], [8, 1], [9, 1], [9, 15],
    [9, 24], [10, 8, true, 9], [10, 19], [10, 26], [10, 32], [11, 3], [11, 7],
    // Homily 23 pauses at 11:13 before returning to 11:10–12.
    // Homily 27 already discusses the sword and the world's unworthiness in 11:37–38.
    [11, 13, true], [11, 17], [11, 20], [11, 28], [11, 37, true, 38], [12, 4],
    [12, 11], [12, 14, true, 15], [12, 18], [12, 28, true, 29], [13, 17],
  ]],
]);
function homilyAt(starts, chapter, verse, edge) {
  // A shared opening can span more than one verse.
  return starts.filter(([c, v, split, sharedThrough = v]) => c < chapter ||
    (c === chapter && (split && edge === 'first' ? verse > sharedThrough : verse >= v))).length;
}
let passageCount = 0;
let verseCount = 0;

function checkText(text, context) {
  assert.ok(typeof text === 'string' && text.trim(), context);
  assert.doesNotMatch(text.normalize('NFC'), /[\u1F00-\u1FFF\u0313\u0314\u0342\u0345]/u, context);
  assert.doesNotMatch(text, /https?:\/\/|www\./iu, context);
}

for (const study of studies) {
  const key = study.bookID + '/' + study.chapter;
  assert.ok(!keys.has(key), 'Repeated study ' + key);
  keys.add(key);
  const book = books.find(b => b.id === study.bookID);
  const commentaryRef = commentaryRefs.get(study.bookID);
  const starts = homilyStarts.get(study.bookID);
  const chapter = book?.chapters.find(c => c.number === study.chapter);
  assert.ok(chapter, key);
  checkText(study.title, key);
  const covered = [];
  for (const p of study.passages) {
    const ref = key + '/' + p.start;
    assert.ok(Number.isInteger(p.start) && Number.isInteger(p.end) &&
      p.start > 0 && p.start <= p.end && p.end <= chapter.verses.length, ref);
    for (let n = p.start; n <= p.end; n++) covered.push(n);
    for (const field of ['title', 'summary', 'question', 'interpretation']) {
      checkText(p[field], ref + ' ' + field);
    }
    assert.match(p.question, /;$/u, ref);
    assert.ok(p.sources.length, ref);
    assert.equal(new Set(p.sources.map(s => s.label)).size, p.sources.length, ref);
    let hasDirectCitation = false;
    for (const source of p.sources) {
      checkText(source.label, ref);
      assert.ok(!Object.hasOwn(source, 'url'), ref + ' must use a plain-text source');
      if (source.label.includes('Στο κατά Ματθαίον')) {
        assert.match(source.label, /Στο κατά Ματθαίον, Ομιλία [1-9]\d*, (?:§§?\d+(?:(?:–|, )\d+)*|στο Ματθ\. \d+,\d+–\d+)$/u, ref);
      }
      if (study.bookID === 'john') {
        // Augustine covers Nicodemus's intervention through the encounter in the temple.
        const augustine = (study.chapter === 7 && p.end === 53) ||
          (study.chapter === 8 && p.start <= 11);
        assert.match(source.label, augustine
          ? /^Αυγουστίνος Ιππώνος, Στο κατά Ιωάννην, Πραγματεία 33, (?:§[2-6]|§§3–4)$/u
          : /^Ιωάννης Χρυσόστομος, Στο κατά Ιωάννην, Ομιλία [1-9]\d*, (?:§[1-9]\d*|§§[1-9]\d*–[1-9]\d*)$/u, ref);
      }
      if (commentaryRef) {
        if (study.bookID === '1cor' && source.label.includes('Περί παρθενίας')) {
          // In Homily 19 Chrysostom also points readers to his treatise on virginity.
          const section = { '7,29–31': '74–75', '7,36–38': '78' };
          const passage = study.chapter + ',' + p.start + '–' + p.end;
          assert.ok(Object.hasOwn(section, passage), ref);
          assert.equal(source.label, 'Ιωάννης Χρυσόστομος, Περί παρθενίας, κεφ. ' +
            section[passage] + ', Α΄ Κορ. ' + passage);
          continue;
        }
        const citation = commentaryRef.exec(source.label);
        assert.ok(citation, ref + ' invalid commentary citation');
        const [number, from, to = from] = citation.slice(-3);
        if (starts) {
          // A secondary citation may explain an earlier verse in the same homily.
          const [homily, chapterNumber, start, end] = [citation[1], number, from, to].map(Number);
          const citedChapter = book.chapters.find(c => c.number === chapterNumber);
          assert.ok(citedChapter && start >= 1 && start <= end && end <= citedChapter.verses.length,
            ref + ' invalid source range');
          // Both ends of the cited range must be discussed in this homily.
          for (const verse of [start, end]) {
            assert.ok(homily >= homilyAt(starts, chapterNumber, verse, 'first') &&
              homily <= homilyAt(starts, chapterNumber, verse, 'last'), ref + ' wrong homily');
          }
          assert.ok(homily >= homilyAt(starts, study.chapter, p.start, 'first') &&
            homily <= homilyAt(starts, study.chapter, p.end, 'last'),
            ref + ' unrelated homily');
          if (chapterNumber === study.chapter && start <= p.end && end >= p.start) {
            hasDirectCitation = true;
          }
          continue;
        }
        // Theophylact explains the cleansing of the temple under the next question about authority.
        if (ref === 'luke/19/45' && p.end === 48) {
          assert.deepEqual([number, from, to], ['20', '1', '8'], ref);
          continue;
        }
        assert.equal(Number(number), study.chapter, ref);
        if (['james', '1peter', '2peter', '1john', '2john', '3john', 'jude', 'revelation'].includes(study.bookID)) {
          assert.deepEqual([Number(from), Number(to)], [p.start, p.end], ref);
        }
        // A commentary section can cover several study passages or just part of one.
        assert.ok(Number(from) >= 1 && Number(from) <= Number(to) && Number(to) <= chapter.verses.length, ref);
        assert.ok(Number(from) <= p.end && Number(to) >= p.start, ref + ' unrelated verse range');
      }
    }
    if (starts) assert.ok(hasDirectCitation, ref + ' missing direct commentary');
    passageCount++;
  }
  assert.deepEqual(covered, chapter.verses.map(v => v.number), key);
  for (const verse of chapter.verses) {
    if (!verse.ancient?.trim()) emptyVerses.push(key + '/' + verse.number);
  }
  verseCount += covered.length;
}
const newTestament = bible.testaments.find(t => t.id === 'nt');
assert.deepEqual(studies.map(s => s.bookID + '/' + s.chapter),
  newTestament.books.flatMap(b => b.chapters.map(c => b.id + '/' + c.number)),
  'Studies must follow the entire New Testament in reading order');
for (const [bookID, chapterCount] of [
  ['matthew', 28], ['mark', 16], ['luke', 24], ['john', 21], ['acts', 28],
  ['romans', 16], ['1cor', 16], ['2cor', 13], ['galatians', 6], ['ephesians', 6],
  ['philippians', 4], ['colossians', 4], ['1thess', 5], ['2thess', 3], ['1tim', 6],
  ['2tim', 4], ['titus', 3], ['philemon', 1], ['hebrews', 13], ['james', 5],
  ['1peter', 5], ['2peter', 3], ['1john', 5], ['2john', 1], ['3john', 1], ['jude', 1],
  ['revelation', 22],
]) {
  const book = books.find(b => b.id === bookID);
  assert.equal(book.chapters.length, chapterCount);
  for (let n = 1; n <= chapterCount; n++) {
    assert.ok(keys.has(bookID + '/' + n), 'Missing ' + bookID + ' ' + n);
  }
}
console.log(studies.length, 'chapters,', passageCount, 'passages,', verseCount, 'verse numbers in order');
assert.deepEqual(emptyVerses, [], 'Empty Greek source text: ' + emptyVerses.join(', '));

// Apostoliki Diakonia marks Mark 7:16 in brackets. Keep the existing verse IDs.
const reading = (id, n, v) => books.find(b => b.id === id).chapters[n - 1].verses[v - 1].ancient;
assert.ok(reading('matthew', 6, 9).includes('προσεύχεσθε ὑμεῖς· Πάτερ ἡμῶν'));
assert.ok(reading('matthew', 6, 10).startsWith('Ἐλθέτω ἡ βασιλεία σου·'));
assert.ok(reading('matthew', 6, 12).includes('ἡμεῖς ἀφίεμεν'));
assert.ok(reading('matthew', 6, 13).endsWith('εἰς τοὺς αἰῶνας· ἀμήν.'));
assert.ok(reading('matthew', 7, 13).startsWith('Εἰσέλθετε διὰ τῆς στενῆς πύλης·'));
assert.ok(reading('matthew', 7, 14).endsWith('οἱ εὑρίσκοντες αὐτήν!'));
assert.ok(reading('matthew', 7, 15).includes('ἐνδύμασι προβάτων, ἔσωθεν δέ εἰσι λύκοι'));
assert.ok(reading('matthew', 13, 46).includes('πέπρακε πάντα ὅσα εἶχε καὶ'));
assert.ok(reading('matthew', 22, 12).startsWith('Καὶ λέγει αὐτῷ· ἑταῖρε,'));
assert.ok(reading('matthew', 27, 57).includes('ἐμαθήτευσε τῷ Ἰησοῦ'));
assert.equal(reading('mark', 7, 16), '[εἴ τις ἔχει ὦτα ἀκούειν, ἀκουέτω].');
assert.ok(reading('luke', 11, 48).endsWith('οἰκοδομεῖτε αὐτῶν τὰ μνημεῖα.'));
assert.ok(reading('luke', 11, 49).endsWith('ἀποκτενοῦσι καὶ ἐκδιώξουσιν,'));
assert.ok(reading('luke', 23, 51).includes('συγκατατεθειμένος'));
assert.ok(reading('john', 3, 13).endsWith('τοῦ ἀνθρώπου ὁ ὢν ἐν τῷ οὐρανῷ.'));
assert.ok(reading('john', 4, 20).startsWith('Οἱ πατέρες ἡμῶν '));
assert.ok(reading('john', 4, 34).includes('Ἰησοῦς· ἐμὸν βρῶμά'));
assert.ok(reading('john', 5, 22).includes('δέδωκε τῷ υἱῷ'));
assert.ok(reading('john', 7, 37).includes('ἔκραξε λέγων· ἐάν τις διψᾷ'));
assert.ok(reading('john', 7, 39).startsWith('Τοῦτο δὲ εἶπε περὶ τοῦ Πνεύματος'));
assert.ok(reading('john', 7, 39).includes('οὔπω γὰρ ἦν Πνεῦμα Ἅγιον,'));
assert.ok(reading('john', 10, 9).includes('ἐξελεύσεται, καὶ νομὴν'));
assert.ok(reading('john', 11, 27).includes('σὺ εἶ ὁ Χριστὸς'));
assert.ok(reading('john', 11, 41).includes('τὸν λίθον οὗ ἦν ὁ τεθνηκὼς κείμενος.'));
assert.ok(reading('john', 12, 30).includes('αὕτη ἡ φωνὴ'));
assert.ok(reading('john', 14, 6).includes('ὁ Ἰησοῦς· ἐγώ εἰμι ἡ ὁδὸς'));
assert.ok(reading('john', 16, 23).endsWith('ἐν τῷ ὀνόματί μου, δώσει ὑμῖν.'));
assert.ok(reading('john', 17, 2).includes('δώσῃ αὐτοῖς ζωὴν αἰώνιον'));
assert.ok(reading('john', 17, 20).includes('τῶν πιστευσόντων'));
assert.ok(reading('john', 17, 21).includes('ἐν ἡμῖν ἓν ὦσιν, ἵνα ὁ κόσμος πιστεύσῃ'));
assert.ok(reading('john', 18, 37).includes('βασιλεύς εἰμι ἐγώ. ἐγὼ εἰς τοῦτο'));
assert.ok(reading('john', 19, 6).includes('σταύρωσον αὐτόν. λέγει'));
assert.ok(reading('john', 19, 31).includes('ἦν· ἦν γὰρ μεγάλη ἡ ἡμέρα ἐκείνη'));
assert.ok(reading('john', 19, 34).includes('τὴν πλευρὰν ἔνυξε,'));
assert.ok(reading('john', 19, 35).includes('ἑωρακὼς μεμαρτύρηκε,'));
assert.ok(reading('john', 20, 16).endsWith('Ραββουνί, ὃ λέγεται, Διδάσκαλε.'));
assert.ok(reading('john', 20, 29).includes('πεπίστευκας· μακάριοι'));
assert.ok(reading('john', 21, 25).endsWith('βιβλία. Ἀμήν.'));
assert.ok(reading('acts', 1, 26).includes('ὁ κλῆρος ἐπὶ Ματθίαν'));
assert.ok(reading('acts', 4, 35).includes('διεδίδετο δὲ ἑκάστῳ'));
assert.ok(reading('acts', 4, 36).includes('Βαρνάβας ὑπὸ τῶν ἀποστόλων'));
assert.ok(reading('acts', 6, 7).includes('τῶν Ἰουδαίων'));
// Keep the app's verse IDs at the chapter boundary, including Saul's approval only once.
assert.ok(reading('acts', 7, 60).endsWith('τὴν ἁμαρτίαν ταύτην. καὶ τοῦτο εἰπὼν ἐκοιμήθη.'));
assert.ok(reading('acts', 8, 1).startsWith('Σαῦλος δὲ ἦν συνευδοκῶν τῇ ἀναιρέσει αὐτοῦ.'));
assert.ok(reading('acts', 8, 37).includes('Πιστεύω τὸν Υἱὸν τοῦ Θεοῦ εἶναι τὸν Ἰησοῦν Χριστόν.'));
assert.ok(reading('acts', 9, 2).startsWith('ᾘτήσατο παρ’ αὐτοῦ'));
assert.ok(reading('acts', 10, 41).includes('συνεπίομεν αὐτῷ'));
assert.ok(reading('acts', 11, 14).endsWith('πᾶς ὁ οἶκός σου.'));
assert.ok(reading('acts', 12, 11).includes('γενόμενος ἐν ἑαυτῷ'));
assert.ok(reading('acts', 13, 23).endsWith('τῷ Ἰσραὴλ σωτηρίαν,'));
assert.ok(reading('acts', 14, 3).includes('τῷ Κυρίῳ μαρτυροῦντι'));
assert.ok(reading('acts', 15, 34).endsWith('τῷ Σίλᾳ ἐπιμεῖναι αὐτοῦ.'));
assert.ok(reading('acts', 16, 34).includes('ἠγαλλιάσατο πανοικὶ'));
assert.ok(reading('acts', 17, 23).includes('Ἀγνώστῳ Θεῷ'));
assert.ok(reading('acts', 18, 21).includes('τὴν ἑορτὴν τὴν ἐρχομένην'));
assert.ok(reading('acts', 19, 29).includes('ἡ πόλις τῆς συγχύσεως'));
assert.ok(reading('acts', 20, 6).endsWith('οὗ διετρίψαμεν ἡμέρας ἑπτά.'));
assert.ok(reading('acts', 20, 35).includes('μνημονεύειν τε τῶν λόγων'));
assert.ok(reading('acts', 20, 38).includes('οὐκέτι μέλλουσι'));
assert.ok(reading('acts', 21, 24).includes('ξυρήσωνται'));
// Preserve the reader's verse boundaries without losing or duplicating either phrase.
assert.ok(reading('acts', 22, 2).endsWith('καί φησιν·'));
assert.ok(reading('acts', 22, 3).startsWith('Ἐγὼ μέν'));
assert.ok(reading('acts', 22, 17).endsWith('γενέσθαι με ἐν ἐκστάσει'));
assert.ok(reading('acts', 22, 18).startsWith('Καὶ ἰδεῖν αὐτὸν λέγοντά μοι·'));
assert.ok(reading('acts', 23, 7).startsWith('Τοῦτο δὲ αὐτοῦ λαλήσαντος'));
assert.ok(reading('acts', 24, 2).endsWith('ὁ Τέρτυλλος λέγων·'));
assert.ok(reading('acts', 24, 3).startsWith('Πολλῆς εἰρήνης'));
assert.ok(reading('acts', 24, 3).includes('προνοίας, πάντῃ τε καὶ πανταχοῦ'));
assert.ok(reading('acts', 24, 16).includes('ἀπρόσκοπτον'));
assert.ok(reading('acts', 24, 23).includes('ἢ προσέρχεσθαι'));
assert.ok(reading('acts', 25, 1).includes('ἐπιβὰς τῇ ἐπαρχίᾳ'));
assert.ok(reading('acts', 26, 20).includes('ἀπαγγέλλω μετανοεῖν'));
assert.ok(reading('acts', 26, 30).includes('Βερνίκη καὶ οἱ συγκαθήμενοι'));
assert.ok(reading('acts', 27, 5).endsWith('εἰς Μύρα τῆς Λυκίας.'));
assert.ok(reading('acts', 27, 17).includes('βοηθείαις ἐχρῶντο'));
assert.ok(reading('acts', 27, 41).endsWith('ὑπὸ τῆς βίας τῶν κυμάτων.'));
assert.ok(reading('acts', 28, 6).includes('ἔλεγον θεὸν αὐτὸν εἶναι.'));
// The reader keeps λέγον with verse 26. Include it just once in the Isaiah passage.
assert.ok(reading('acts', 28, 25).endsWith('πρὸς τοὺς πατέρας ἡμῶν'));
assert.ok(reading('acts', 28, 26).startsWith('Λέγον· Πορεύθητι'));
assert.ok(reading('acts', 28, 31).endsWith('μετὰ πάσης παρρησίας ἀκωλύτως.'));
assert.ok(reading('romans', 1, 16).includes('τὸ εὐαγγέλιον τοῦ Χριστοῦ· δύναμις'));
assert.ok(reading('romans', 2, 15).includes('συμμαρτυρούσης αὐτῶν τῆς συνειδήσεως'));
assert.ok(reading('romans', 2, 16).includes('ὅτε κρινεῖ ὁ Θεὸς'));
assert.ok(reading('romans', 3, 4).includes('καὶ νικήσῃς ἐν τῷ κρίνεσθαί σε'));
assert.ok(reading('romans', 3, 31).endsWith('νόμον ἱστῶμεν.'));
assert.ok(reading('romans', 4, 8).includes('ᾧ οὐ μὴ λογίσηται'));
assert.ok(reading('romans', 4, 19).endsWith('τὴν νέκρωσιν τῆς μήτρας Σάρρας·'));
assert.ok(reading('romans', 5, 1).includes('εἰρήνην ἔχομεν πρὸς τὸν Θεὸν'));
assert.ok(reading('romans', 5, 16).includes('τὸ μὲν γὰρ κρῖμα'));
assert.ok(reading('romans', 6, 1).includes('ἐπιμενοῦμεν τῇ ἁμαρτίᾳ'));
assert.ok(reading('romans', 6, 11).endsWith('ἐν Χριστῷ Ἰησοῦ τῷ Κυρίῳ ἡμῶν.'));
// Keep the reader's existing boundary even where the parallel edition splits the sentence differently.
assert.ok(reading('romans', 7, 9).endsWith('ἡ ἁμαρτία ἀνέζησεν, ἐγὼ δὲ ἀπέθανον,'));
assert.ok(reading('romans', 7, 10).startsWith('Καὶ εὑρέθη μοι ἡ ἐντολὴ'));
assert.ok(reading('romans', 8, 1).endsWith('Ἰησοῦ μὴ κατὰ σάρκα περιπατοῦσιν, ἀλλὰ κατὰ Πνεῦμα.'));
assert.ok(reading('romans', 8, 26).includes('τί προσευξόμεθα καθὸ δεῖ'));
assert.ok(reading('romans', 8, 27).startsWith('Ὁ δὲ ἐρευνῶν τὰς καρδίας'));
assert.ok(reading('romans', 9, 16).includes('τοῦ ἐλεοῦντος Θεοῦ'));
assert.ok(reading('romans', 10, 14).includes('ἐπικαλέσονται'));
assert.ok(reading('romans', 11, 23).includes('ἐγκεντρισθήσονται· δυνατὸς γὰρ ὁ Θεός'));
assert.ok(reading('romans', 12, 2).includes('μεταμορφοῦσθαι τῇ ἀνακαινώσει τοῦ νοὸς ὑμῶν,'));
assert.ok(reading('romans', 12, 14).includes('τοὺς διώκοντας ὑμᾶς, εὐλογεῖτε'));
assert.ok(reading('romans', 13, 8).includes('ἀγαπᾶν ἀλλήλους. ὁ γὰρ ἀγαπῶν'));
assert.ok(reading('romans', 13, 13).includes('κοίταις καὶ ἀσελγείαις'));
assert.ok(reading('romans', 14, 6).includes('Κυρίῳ οὐ φρονεῖ.'));
assert.ok(reading('romans', 14, 21).includes('προσκόπτει ἢ σκανδαλίζεται ἢ ἀσθενεῖ'));
assert.ok(reading('romans', 14, 22).startsWith('Σὺ πίστιν ἔχεις;'));
const romans = books.find(b => b.id === 'romans');
assert.deepEqual(romans.chapters.slice(8).map(c => c.verses.length), [33, 21, 36, 21, 14, 26, 33, 24]);
for (const chapter of romans.chapters) {
  for (const verse of chapter.verses) {
    assert.doesNotMatch(verse.ancient, /\d+:\d+/, 'Embedded verse label in Romans');
  }
}
assert.ok(reading('romans', 14, 24).startsWith('Τῷ δὲ δυναμένῳ'));
assert.ok(reading('romans', 14, 26).startsWith('μόνῳ σοφῷ Θεῷ'));
assert.ok(reading('romans', 15, 11).includes('ἐπαινέσατε'));
assert.ok(reading('romans', 16, 5).startsWith('Καὶ τὴν κατ’ οἶκον αὐτῶν ἐκκλησίαν. ἀσπάσασθε Ἐπαίνετον'));
assert.ok(reading('romans', 16, 23).includes('τῆς ἐκκλησίας ὅλης. ἀσπάζεται'));
assert.ok(reading('romans', 16, 24).endsWith('μετὰ πάντων ὑμῶν· ἀμήν.'));
// Apostoliki Diakonia supplies the verse divisions, including the five pairs below.
// Retain these readings from the Church's Myriobiblos edition where the
// online texts differ in spelling, breathing, or inflection.
for (const [chapter, verse, word] of [
  [1, 4, 'δοθείσῃ'], [4, 4, 'ἐμαυτῷ'], [4, 21, 'ῥάβδῳ'],
  [5, 11, 'συναναμίγνυσθαι'], [8, 8, 'περισσεύομεν'],
  [9, 27, 'ὑπωπιάζω'], [10, 30, 'εὐχαριστῶ'], [10, 32, 'Ἀπρόσκοποι'],
  [14, 37, 'ἐπιγινωσκέτω'], [15, 2, 'εἰκῇ'], [15, 52, 'ῥιπῇ'], [15, 54, 'νῖκος'],
]) {
  assert.ok(reading('1cor', chapter, verse).includes(word), '1cor ' + chapter + ',' + verse);
}
assert.ok(reading('1cor', 1, 20).includes('συζητητὴς τοῦ αἰῶνος τούτου;'));
assert.ok(reading('1cor', 1, 25).endsWith('ἰσχυρότερον τῶν ἀνθρώπων ἐστί.'));
assert.ok(reading('1cor', 2, 10).includes('τοῦ Πνεύματος αὐτοῦ· τὸ γὰρ Πνεῦμα πάντα ἐρευνᾷ'));
assert.ok(reading('1cor', 3, 2).endsWith('ἔτι γὰρ σαρκικοί ἐστε.'));
assert.ok(reading('1cor', 3, 3).startsWith('Ὅπου γὰρ'));
assert.ok(reading('1cor', 3, 5).includes('ἀλλ’ ἢ διάκονοι'));
assert.ok(reading('1cor', 4, 21).endsWith('ἐν ἀγάπῃ πνεύματί τε πρᾳότητος;'));
assert.ok(reading('1cor', 5, 2).includes('ἐξαρθῇ'));
assert.ok(reading('1cor', 5, 5).endsWith('ἐν τῇ ἡμέρᾳ τοῦ Κυρίου Ἰησοῦ.'));
assert.ok(reading('1cor', 6, 5).includes('σοφὸς οὐδὲ εἷς'));
assert.ok(reading('1cor', 6, 20).includes('σώματι ὑμῶν καὶ ἐν τῷ πνεύματι ὑμῶν'));
assert.ok(reading('1cor', 7, 5).includes('σχολάζητε τῇ νηστείᾳ καὶ τῇ προσευχῇ'));
assert.ok(reading('1cor', 7, 34).startsWith('Μεμέρισται καὶ ἡ γυνὴ καὶ ἡ παρθένος.'));
assert.ok(reading('1cor', 8, 1).endsWith('πάντες γνῶσιν ἔχομεν.'));
assert.ok(reading('1cor', 8, 2).startsWith('Ἡ γνῶσις φυσιοῖ, ἡ δὲ ἀγάπη οἰκοδομεῖ.'));
assert.ok(reading('1cor', 8, 10).includes('ἐν εἰδωλείῳ'));
assert.ok(reading('1cor', 9, 1).startsWith('Οὐκ εἰμὶ ἀπόστολος; οὐκ εἰμὶ ἐλεύθερος;'));
assert.ok(reading('1cor', 10, 20).endsWith('κοινωνοὺς τῶν δαιμονίων γίνεσθαι.'));
assert.ok(reading('1cor', 11, 23).endsWith('ἄρτον καὶ εὐχαριστήσας ἔκλασε καὶ εἶπε·'));
assert.ok(reading('1cor', 11, 24).startsWith('Λάβετε φάγετε·'));
assert.ok(reading('1cor', 12, 4).includes('τὸ δὲ αὐτὸ Πνεῦμα'));
assert.ok(reading('1cor', 12, 8).startsWith('ᾯ μὲν γὰρ διὰ τοῦ Πνεύματος'));
assert.ok(reading('1cor', 13, 3).includes('ἵνα καυθήσωμαι'));
assert.ok(reading('1cor', 13, 4).startsWith('Ἡ ἀγάπη μακροθυμεῖ, χρηστεύεται,'));
assert.ok(reading('1cor', 14, 5).includes('ἐκτὸς εἰ μὴ διερμηνεύῃ'));
assert.ok(reading('1cor', 14, 30).includes('ἄλλῳ ἀποκαλυφθῇ καθημένῳ'));
assert.ok(reading('1cor', 14, 33).endsWith('ἀλλὰ εἰρήνης.'));
assert.ok(reading('1cor', 14, 34).startsWith('Ὡς ἐν πάσαις ταῖς ἐκκλησίαις τῶν ἁγίων,'));
assert.ok(reading('1cor', 15, 4).includes('τῇ τρίτῃ ἡμέρᾳ'));
assert.ok(reading('1cor', 15, 49).includes('φορέσομεν καὶ τὴν εἰκόνα'));
assert.ok(reading('1cor', 15, 51).includes('πάντες μὲν οὐ κοιμηθησόμεθα, πάντες δὲ ἀλλαγησόμεθα'));
assert.ok(reading('1cor', 16, 10).endsWith('μή τις οὖν αὐτὸν ἐξουθενήσῃ.'));
assert.ok(reading('1cor', 16, 11).startsWith('Προπέμψατε δὲ αὐτὸν ἐν εἰρήνῃ'));
// Myriobiblos resolves a duplicated sigma, two breathings, a split word
// and the readings at 9:2 and 9:7 in Apostoliki Diakonia's online text.
assert.ok(reading('2cor', 1, 5).includes('καθὼς περισσεύει τὰ παθήματα'));
assert.ok(reading('2cor', 1, 10).includes('καὶ ῥύεται,'));
assert.ok(reading('2cor', 1, 10).endsWith('ἔτι ῥύσεται,'));
assert.ok(reading('2cor', 2, 10).startsWith('ᾯ δέ τι χαρίζεσθε'));
assert.ok(reading('2cor', 3, 6).includes('τὸ γὰρ γράμμα ἀποκτέννει,'));
assert.ok(reading('2cor', 4, 6).includes('ἐκ σκότους φῶς λάμψαι'));
assert.equal(reading('2cor', 5, 14), 'Ἡ γὰρ ἀγάπη τοῦ Χριστοῦ συνέχει ἡμᾶς,');
assert.ok(reading('2cor', 5, 15).startsWith('Κρίναντας τοῦτο, ὅτι εἰ εἷς ὑπὲρ πάντων ἀπέθανεν,'));
assert.ok(reading('2cor', 5, 21).endsWith('δικαιοσύνη Θεοῦ ἐν αὐτῷ.'));
assert.ok(reading('2cor', 6, 17).includes('ἐξέλθατε ἐκ μέσου αὐτῶν'));
assert.ok(reading('2cor', 7, 12).includes('τὴν σπουδὴν ὑμῶν τὴν ὑπὲρ ἡμῶν'));
assert.ok(reading('2cor', 8, 2).includes('ἡ κατὰ βάθος πτωχεία'));
assert.ok(reading('2cor', 9, 2).includes('ἣν ὑπὲρ ὑμῶν καυχῶμαι'));
assert.ok(reading('2cor', 9, 5).endsWith('καὶ μὴ ὡς πλεονεξίαν.'));
assert.ok(reading('2cor', 9, 7).includes('προαιρεῖται τῇ καρδίᾳ,'));
assert.ok(reading('2cor', 10, 1).includes('τῆς πρᾳότητος καὶ ἐπιεικείας'));
assert.ok(reading('2cor', 11, 8).endsWith('οὐ κατενάρκησα οὐδενός·'));
assert.ok(reading('2cor', 11, 9).startsWith('Τὸ γὰρ ὑστέρημά μου'));
assert.ok(reading('2cor', 12, 4).includes('ἄρρητα ῥήματα'));
assert.ok(reading('2cor', 12, 20).includes('μήπως ἔρεις, ζῆλοι,'));
assert.ok(reading('2cor', 13, 5).includes('ἐν ὑμῖν ἐστιν; εἰ μή τι'));
// Both Church editions place the two greetings together in 13:12.
assert.equal(books.find(b => b.id === '2cor').chapters[12].verses.length, 13);
assert.equal(reading('2cor', 13, 12), 'Ἀσπάσασθε ἀλλήλους ἐν ἁγίῳ φιλήματι. ἀσπάζονται ὑμᾶς οἱ ἅγιοι πάντες.');
assert.ok(reading('2cor', 13, 13).startsWith('Ἡ χάρις τοῦ Κυρίου Ἰησοῦ Χριστοῦ'));
assert.ok(reading('2cor', 13, 13).endsWith('μετὰ πάντων ὑμῶν· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === 'galatians').chapters.map(c => c.verses.length),
  [24, 21, 29, 31, 26, 18]);
assert.ok(reading('galatians', 1, 5).startsWith('ᾯ ἡ δόξα'));
assert.ok(reading('galatians', 1, 8).includes('εὐαγγελίζηται'));
// Myriobiblos preserves the final nu in the article at 1:24.
assert.ok(reading('galatians', 1, 24).endsWith('τὸν Θεόν.'));
assert.ok(reading('galatians', 2, 9).includes('Βαρνάβᾳ κοινωνίας'));
assert.ok(reading('galatians', 3, 11).includes('δῆλον· ὅτι ὁ δίκαιος'));
assert.ok(reading('galatians', 3, 19).includes('ἄχρις οὗ ἔλθῃ τὸ σπέρμα'));
assert.ok(reading('galatians', 3, 23).includes('συγκεκλεισμένοι'));
// Follow Apostoliki Diakonia where the parallel edition reads ἡμῶν.
assert.ok(reading('galatians', 4, 6).includes('εἰς τὰς καρδίας ὑμῶν, κρᾶζον·'));
assert.ok(reading('galatians', 4, 18).includes('τὸ ζηλοῦσθαι'));
assert.ok(reading('galatians', 4, 23).endsWith('διὰ τῆς ἐπαγγελίας.'));
assert.ok(reading('galatians', 4, 25).includes('συστοιχεῖ'));
assert.ok(reading('galatians', 4, 27).includes('ῥῆξον καὶ βόησον'));
assert.ok(reading('galatians', 5, 1).startsWith('Τῇ ἐλευθερίᾳ οὖν, ᾗ Χριστὸς'));
assert.ok(reading('galatians', 5, 17).includes('ἃ ἂν θέλητε'));
assert.ok(reading('galatians', 5, 19).includes('μοιχεία, πορνεία,'));
assert.ok(reading('galatians', 5, 20).includes('ἔχθραι, ἔρεις, ζῆλοι, θυμοί,'));
assert.ok(reading('galatians', 5, 23).startsWith('Πρᾳότης, ἐγκράτεια·'));
assert.ok(reading('galatians', 6, 1).includes('ἐν πνεύματι πρᾳότητος,'));
assert.ok(reading('galatians', 6, 2).includes('ἀναπληρώσατε τὸν νόμον'));
assert.ok(reading('galatians', 6, 9).includes('μὴ ἐκκακῶμεν·'));
assert.ok(reading('galatians', 6, 18).endsWith('ἀδελφοί· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === 'ephesians').chapters.map(c => c.verses.length),
  [23, 22, 21, 32, 33, 24]);
assert.ok(reading('ephesians', 1, 6).includes('ἐν ᾗ ἐχαρίτωσεν'));
// Both Church texts put ἐν αὐτῷ at the end of verse 10.
assert.ok(reading('ephesians', 1, 10).endsWith('γῆς, ἐν αὐτῷ,'));
assert.ok(reading('ephesians', 1, 11).startsWith('Ἐν ᾧ καὶ ἐκληρώθημεν'));
assert.ok(reading('ephesians', 1, 12).includes('ἐν τῷ Χριστῷ'));
assert.ok(reading('ephesians', 2, 19).includes('συμπολῖται τῶν ἁγίων'));
assert.ok(reading('ephesians', 2, 21).includes('πᾶσα ἡ οἰκοδομὴ'));
assert.ok(reading('ephesians', 3, 6).includes('συγκληρονόμα καὶ σύσσωμα καὶ συμμέτοχα'));
assert.ok(reading('ephesians', 3, 12).endsWith('διὰ πίστεως αὐτοῦ.'));
assert.ok(reading('ephesians', 3, 18).startsWith('Ἐν ἀγάπῃ ἐρριζωμένοι'));
// Preserve the readings of Apostoliki Diakonia where the parallel edition differs.
assert.ok(reading('ephesians', 4, 6).endsWith('ἐν πᾶσιν ἡμῖν.'));
assert.ok(reading('ephesians', 4, 32).endsWith('ἐχαρίσατο ἡμῖν.'));
assert.ok(reading('ephesians', 5, 25).includes('τὰς γυναῖκας ἑαυτῶν, καθὼς'));
assert.ok(reading('ephesians', 5, 29).includes('ὁ Κύριος τὴν ἐκκλησίαν'));
assert.ok(reading('ephesians', 6, 8).includes('κομιεῖται'));
assert.ok(reading('ephesians', 6, 16).startsWith('Ἐπὶ πᾶσιν'));
assert.ok(reading('ephesians', 6, 17).includes('ῥῆμα Θεοῦ'));
assert.ok(reading('ephesians', 6, 24).endsWith('ἐν ἀφθαρσίᾳ· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === 'philippians').chapters.map(c => c.verses.length),
  [30, 30, 21, 23]);
assert.ok(reading('philippians', 1, 7).includes('συγκοινωνούς μου τῆς χάριτος'));
assert.ok(reading('philippians', 1, 16).includes('θλῖψιν ἐπιφέρειν τοῖς δεσμοῖς μου'));
assert.ok(reading('philippians', 1, 25).includes('μενῶ καὶ συμπαραμενῶ'));
assert.ok(reading('philippians', 2, 3).includes('ἢ κενοδοξίαν, ἀλλὰ τῇ ταπεινοφροσύνῃ'));
assert.ok(reading('philippians', 2, 5).startsWith('Τοῦτο γὰρ φρονείσθω'));
assert.ok(reading('philippians', 2, 21).endsWith('τὰ τοῦ Χριστοῦ Ἰησοῦ.'));
assert.ok(reading('philippians', 2, 30).includes('παραβουλευσάμενος τῇ ψυχῇ'));
assert.ok(reading('philippians', 3, 10).includes('τὴν κοινωνίαν τῶν παθημάτων αὐτοῦ'));
assert.ok(reading('philippians', 3, 11).endsWith('ἐξανάστασιν τῶν νεκρῶν.'));
// Both Church editions start the runner's image at 3:14.
assert.ok(reading('philippians', 3, 13).endsWith('λογίζομαι κατειληφέναι·'));
assert.ok(reading('philippians', 3, 14).startsWith('Ἓν δέ, τὰ μὲν ὀπίσω ἐπιλανθανόμενος'));
assert.ok(reading('philippians', 3, 16).endsWith('στοιχεῖν κανόνι, τὸ αὐτὸ φρονεῖν.'));
assert.ok(reading('philippians', 4, 3).includes('Σύζυγε γνήσιε, συλλαμβάνου αὐταῖς'));
assert.equal(reading('philippians', 4, 13), 'Πάντα ἰσχύω ἐν τῷ ἐνδυναμοῦντί με Χριστῷ.');
assert.ok(reading('philippians', 4, 22).endsWith('οἱ ἐκ τῆς Καίσαρος οἰκίας.'));
assert.equal(reading('philippians', 4, 23), 'Ἡ χάρις τοῦ Κυρίου Ἰησοῦ Χριστοῦ μετὰ πάντων ὑμῶν· ἀμήν.');
assert.deepEqual(books.find(b => b.id === 'colossians').chapters.map(c => c.verses.length),
  [29, 23, 25, 18]);
assert.ok(reading('colossians', 1, 2).startsWith('Τοῖς ἐν Κολοσσαῖς ἁγίοις'));
assert.ok(reading('colossians', 1, 7).includes('πιστὸς ὑπὲρ ὑμῶν διάκονος'));
assert.ok(reading('colossians', 1, 28).endsWith('τέλειον ἐν Χριστῷ Ἰησοῦ·'));
assert.ok(reading('colossians', 2, 1).includes('τῶν ἐν Λαοδικείᾳ'));
assert.ok(reading('colossians', 2, 2).includes('συμβιβασθέντων ἐν ἀγάπῃ'));
assert.ok(reading('colossians', 2, 16).includes('ἑορτῆς ἢ νουμηνίας ἢ σαββάτων'));
assert.ok(reading('colossians', 2, 18).includes('ἃ μὴ ἑώρακεν'));
assert.ok(reading('colossians', 2, 21).endsWith('μηδὲ θίγῃς –'));
assert.ok(reading('colossians', 2, 22).includes('τῇ ἀποχρήσει – κατὰ τὰ ἐντάλματα'));
assert.ok(reading('colossians', 3, 4).includes('ἡ ζωὴ ἡμῶν'));
assert.ok(reading('colossians', 3, 12).includes('πρᾳότητα, μακροθυμίαν'));
assert.ok(reading('colossians', 3, 13).includes('ὁ Χριστὸς ἐχαρίσατο ὑμῖν'));
assert.ok(reading('colossians', 3, 25).endsWith('καὶ οὐκ ἔστι προσωποληψία.'));
assert.ok(reading('colossians', 4, 8).includes('ἵνα γνῷ τὰ περὶ ὑμῶν'));
assert.ok(reading('colossians', 4, 9).startsWith('Σὺν Ὀνησίμῳ'));
assert.ok(reading('colossians', 4, 10).includes('Βαρνάβα, – περὶ οὗ'));
assert.ok(reading('colossians', 4, 16).includes('ἐκ Λαοδικείας'));
assert.ok(reading('colossians', 4, 18).endsWith('Ἡ χάρις μεθ’ ὑμῶν· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === '1thess').chapters.map(c => c.verses.length),
  [10, 20, 13, 18, 28]);
assert.ok(reading('1thess', 1, 1).includes('εἰρήνη ἀπὸ Θεοῦ πατρὸς ἡμῶν'));
assert.ok(reading('1thess', 1, 10).includes('Ἰησοῦν τὸν ῥυόμενον ἡμᾶς'));
assert.ok(reading('1thess', 2, 5).endsWith('ἐν προφάσει πλεονεξίας, Θεὸς μάρτυς,'));
assert.ok(reading('1thess', 2, 8).includes('ὁμειρόμενοι ὑμῶν'));
assert.ok(reading('1thess', 2, 16).endsWith('ἐπ’ αὐτοὺς ἡ ὀργὴ εἰς τέλος.'));
assert.ok(reading('1thess', 3, 1).endsWith('καταλειφθῆναι ἐν Ἀθήναις μόνοι,'));
assert.ok(reading('1thess', 3, 8).includes('νῦν ζῶμεν, ἐὰν ὑμεῖς στήκητε'));
assert.ok(reading('1thess', 4, 6).endsWith('προείπομεν ὑμῖν καὶ διεμαρτυράμεθα.'));
assert.ok(reading('1thess', 4, 13).includes('περὶ τῶν κεκοιμημένων'));
assert.ok(reading('1thess', 4, 17).includes('ἅμα σὺν αὐτοῖς ἁρπαγησόμεθα'));
assert.ok(reading('1thess', 5, 3).includes('ὥσπερ ἡ ὠδὶν'));
// Apostoliki Diakonia has ὑμεῖς here. Myriobiblos and Chrysostom (Homily 9)
// have ἡμεῖς, matching the first-person νήφωμεν.
assert.ok(reading('1thess', 5, 8).startsWith('Ἡμεῖς δὲ ἡμέρας ὄντες νήφωμεν,'));
assert.ok(reading('1thess', 5, 13).endsWith('εἰρηνεύετε ἐν ἑαυτοῖς.'));
assert.ok(reading('1thess', 5, 27).endsWith('πᾶσι τοῖς ἁγίοις ἀδελφοῖς.'));
assert.ok(reading('1thess', 5, 28).endsWith('Ἰησοῦ Χριστοῦ μεθ’ ὑμῶν· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === '2thess').chapters.map(c => c.verses.length),
  [12, 17, 18]);
assert.ok(reading('2thess', 1, 4).includes('ἐν πᾶσι τοῖς διωγμοῖς'));
assert.ok(reading('2thess', 1, 8).endsWith('τοῦ Κυρίου ἡμῶν Ἰησοῦ Χριστοῦ,'));
assert.ok(reading('2thess', 1, 10).includes('ἐν πᾶσι τοῖς πιστεύσασιν'));
// Use Apostoliki Diakonia's readings where Myriobiblos differs at 2:2, 2:4 and 3:14.
assert.ok(reading('2thess', 2, 2).includes('μήτε θροεῖσθαι μήτε διὰ πνεύματος'));
assert.ok(reading('2thess', 2, 4).includes('ναὸν τοῦ Θεοῦ ὡς Θεὸν καθίσαι'));
assert.ok(reading('2thess', 2, 8).includes('ὁ Κύριος ἀναλώσει τῷ πνεύματι'));
assert.ok(reading('2thess', 2, 13).includes('εἵλετο ὑμᾶς ὁ Θεὸς ἀπ’ ἀρχῆς'));
assert.ok(reading('2thess', 3, 2).includes('ἵνα ῥυσθῶμεν'));
assert.ok(reading('2thess', 3, 12).startsWith('Τοῖς δὲ τοιούτοις'));
assert.ok(reading('2thess', 3, 13).endsWith('μὴ ἐκκακήσητε καλοποιοῦντες.'));
assert.ok(reading('2thess', 3, 14).includes('μὴ συναναμίγνυσθε αὐτῷ'));
assert.equal(reading('2thess', 3, 17),
  'Ὁ ἀσπασμὸς τῇ ἐμῇ χειρὶ Παύλου, ὅ ἐστι σημεῖον ἐν πάσῃ ἐπιστολῇ· οὕτω γράφω.');
assert.ok(reading('2thess', 3, 18).endsWith('μετὰ πάντων ὑμῶν· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === '1tim').chapters.map(c => c.verses.length),
  [20, 15, 16, 16, 25, 21]);
assert.ok(reading('1tim', 1, 9).includes('ἀσεβέσι καὶ ἁμαρτωλοῖς'));
assert.ok(reading('1tim', 1, 13).includes('διώκτην καὶ ὑβριστήν'));
assert.ok(reading('1tim', 2, 9).includes('πλέγμασιν ἢ χρυσῷ ἢ μαργαρίταις'));
assert.ok(reading('1tim', 2, 14).includes('ἀπατηθεῖσα'));
assert.ok(reading('1tim', 3, 2).includes('ἀνεπίληπτον'));
assert.ok(reading('1tim', 3, 4).endsWith('μετὰ πάσης σεμνότητος· –'));
assert.ok(reading('1tim', 3, 5).endsWith('Θεοῦ ἐπιμελήσεται; –'));
assert.ok(reading('1tim', 3, 16).endsWith('ἀνελήφθη ἐν δόξῃ.'));
assert.ok(reading('1tim', 4, 1).includes('Πνεῦμα ῥητῶς λέγει'));
assert.ok(reading('1tim', 4, 3).includes('μετάληψιν'));
assert.ok(reading('1tim', 4, 8).includes('ἐπαγγελίας ἔχουσα'));
assert.ok(reading('1tim', 4, 10).includes('ὀνειδιζόμεθα,'));
assert.ok(reading('1tim', 5, 7).includes('ἀνεπίληπτοι'));
assert.ok(reading('1tim', 5, 16).includes('πιστὸς ἢ πιστὴ'));
assert.ok(reading('1tim', 5, 21).endsWith('κατὰ πρόσκλισιν.'));
assert.ok(reading('1tim', 6, 2).endsWith('οἱ τῆς εὐεργεσίας ἀντιλαμβανόμενοι.'));
assert.ok(reading('1tim', 6, 3).startsWith('Ταῦτα δίδασκε καὶ παρακάλει. εἴ τις'));
assert.ok(reading('1tim', 6, 5).startsWith('Παραδιατριβαὶ'));
assert.ok(reading('1tim', 6, 10).startsWith('Ῥίζα γὰρ πάντων'));
assert.ok(reading('1tim', 6, 13).includes('ἐπὶ Ποντίου Πιλάτου'));
assert.ok(reading('1tim', 6, 20).startsWith('Ὦ Τιμόθεε, τὴν παρακαταθήκην φύλαξον'));
assert.ok(reading('1tim', 6, 21).endsWith('Ἡ χάρις μετὰ σοῦ· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === '2tim').chapters.map(c => c.verses.length),
  [18, 26, 17, 22]);
assert.ok(reading('2tim', 1, 8).includes('συγκακοπάθησον τῷ εὐαγγελίῳ'));
assert.ok(reading('2tim', 1, 11).endsWith('καὶ διδάσκαλος ἐθνῶν.'));
assert.ok(reading('2tim', 1, 15).endsWith('Φύγελλος καὶ Ἑρμογένης.'));
assert.ok(reading('2tim', 1, 17).includes('ἐν Ῥώμῃ'));
assert.ok(reading('2tim', 2, 7).startsWith('Νόει ἃ λέγω· δῴη γάρ σοι'));
assert.ok(reading('2tim', 2, 12).includes('συμβασιλεύσομεν· εἰ ἀρνούμεθα'));
assert.ok(reading('2tim', 2, 25).includes('μήποτε δῷ αὐτοῖς ὁ Θεὸς μετάνοιαν'));
assert.ok(reading('2tim', 3, 8).includes('Ἰαννῆς καὶ Ἰαμβρῆς'));
assert.ok(reading('2tim', 3, 9).endsWith('ὡς καὶ ἡ ἐκείνων ἐγένετο.'));
assert.ok(reading('2tim', 3, 13).startsWith('Πονηροὶ δὲ ἄνθρωποι'));
assert.ok(reading('2tim', 3, 16).includes('πρὸς ἔλεγχον, πρὸς ἐπανόρθωσιν'));
assert.equal(reading('2tim', 4, 7),
  'Τὸν ἀγῶνα τὸν καλὸν ἠγώνισμαι, τὸν δρόμον τετέλεκα, τὴν πίστιν τετήρηκα·');
assert.ok(reading('2tim', 4, 8).endsWith('ἠγαπηκόσι τὴν ἐπιφάνειαν αὐτοῦ.'));
assert.ok(reading('2tim', 4, 13).startsWith('Τὸν φαιλόνην, ὃν ἀπέλιπον ἐν Τρῳάδι'));
assert.ok(reading('2tim', 4, 14).includes('ἀποδῴη αὐτῷ ὁ Κύριος'));
assert.ok(reading('2tim', 4, 16).endsWith('μὴ αὐτοῖς λογισθείη·'));
assert.ok(reading('2tim', 4, 17).includes('Ὁ δὲ Κύριός μοι παρέστη'));
assert.ok(reading('2tim', 4, 18).startsWith('Καὶ ῥύσεταί με ὁ Κύριος'));
assert.ok(reading('2tim', 4, 22).endsWith('Ἡ χάρις μεθ’ ὑμῶν· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === 'titus').chapters.map(c => c.verses.length),
  [16, 15, 15]);
assert.ok(reading('titus', 1, 1).startsWith('Παῦλος, δοῦλος Θεοῦ'));
assert.ok(reading('titus', 1, 4).includes('χάρις, ἔλεος, εἰρήνη'));
assert.ok(reading('titus', 1, 5).includes('κατέλιπόν σε ἐν Κρήτῃ,'));
assert.ok(reading('titus', 1, 12).includes('προφήτης· Κρῆτες'));
assert.ok(reading('titus', 2, 5).includes('ἁγνάς, οἰκουρούς, ἀγαθάς'));
assert.ok(reading('titus', 2, 7).endsWith('ἀδιαφθορίαν, σεμνότητα, ἀφθαρσίαν,'));
assert.ok(reading('titus', 2, 8).endsWith('περὶ ἡμῶν λέγειν φαῦλον.'));
assert.ok(reading('titus', 2, 13).endsWith('τοῦ μεγάλου Θεοῦ καὶ σωτῆρος ἡμῶν Ἰησοῦ Χριστοῦ,'));
assert.ok(reading('titus', 3, 1).startsWith('Ὑπομίμνησκε αὐτοὺς'));
assert.ok(reading('titus', 3, 2).includes('πρᾳότητα πρὸς πάντας'));
assert.ok(reading('titus', 3, 3).startsWith('Ἦμεν γάρ ποτε'));
assert.ok(reading('titus', 3, 5).includes('ἔλεον ἔσωσεν ἡμᾶς διὰ λουτροῦ παλιγγενεσίας'));
assert.ok(reading('titus', 3, 8).startsWith('Πιστὸς ὁ λόγος·'));
assert.ok(reading('titus', 3, 9).includes('καὶ ἔρεις καὶ μάχας νομικὰς περιΐστασο·'));
assert.ok(reading('titus', 3, 12).includes('Ἀρτεμᾶν πρός σε ἢ Τυχικόν'));
assert.ok(reading('titus', 3, 13).startsWith('Ζηνᾶν τὸν νομικὸν καὶ Ἀπολλὼ'));
assert.ok(reading('titus', 3, 15).endsWith('Ἡ χάρις μετὰ πάντων ὑμῶν· ἀμήν.'));
assert.equal(books.find(b => b.id === 'philemon').chapters[0].verses.length, 25);
assert.ok(reading('philemon', 1, 1).startsWith('Παῦλος, δέσμιος Χριστοῦ Ἰησοῦ,'));
assert.ok(reading('philemon', 1, 2).includes('Ἀπφίᾳ τῇ ἀγαπητῇ'));
assert.ok(reading('philemon', 1, 6).endsWith('εἰς Χριστὸν Ἰησοῦν.'));
assert.ok(reading('philemon', 1, 7).startsWith('Χάριν γὰρ ἔχομεν'));
assert.ok(reading('philemon', 1, 9).includes('παρακαλῶ· τοιοῦτος ὤν, ὡς Παῦλος πρεσβύτης,'));
assert.ok(reading('philemon', 1, 10).endsWith('ἐν τοῖς δεσμοῖς μου, Ὀνήσιμον,'));
// The Greek edition places the return of Onesimus at the end of verse 11.
assert.ok(reading('philemon', 1, 11).endsWith('ὃν ἀνέπεμψα·'));
assert.equal(reading('philemon', 1, 12), 'Σὺ δὲ αὐτόν, τοῦτ’ ἔστι τὰ ἐμὰ σπλάγχνα, προσλαβοῦ·');
assert.ok(reading('philemon', 1, 13).endsWith('ἐν τοῖς δεσμοῖς τοῦ εὐαγγελίου·'));
assert.ok(reading('philemon', 1, 14).endsWith('ᾖ, ἀλλὰ κατὰ ἑκούσιον.'));
assert.ok(reading('philemon', 1, 16).endsWith('καὶ ἐν σαρκὶ καὶ ἐν Κυρίῳ!'));
assert.equal(reading('philemon', 1, 18), 'Εἰ δέ τι ἠδίκησέ σε ἢ ὀφείλει, τοῦτο ἐμοὶ ἐλλόγει·');
assert.ok(reading('philemon', 1, 20).endsWith('ἀνάπαυσόν μου τὰ σπλάγχνα ἐν Κυρίῳ.'));
assert.ok(reading('philemon', 1, 21).endsWith('ὑπὲρ ὃ λέγω ποιήσεις.'));
assert.ok(reading('philemon', 1, 25).endsWith('μετὰ τοῦ πνεύματος ὑμῶν· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === 'hebrews').chapters.map(c => c.verses.length),
  [14, 18, 19, 16, 14, 20, 28, 13, 28, 39, 40, 29, 25]);
assert.ok(reading('hebrews', 1, 1).endsWith('ἐλάλησεν ἡμῖν ἐν υἱῷ,'));
assert.ok(reading('hebrews', 1, 2).endsWith('δι’ οὗ καὶ τοὺς αἰῶνας ἐποίησεν·'));
assert.ok(reading('hebrews', 1, 8).endsWith('ῥάβδος εὐθύτητος ἡ ῥάβδος τῆς βασιλείας σου.'));
// Myriobiblos and Chrysostom, Homily 3, confirm “hated” despite the online typo “imitated”.
assert.ok(reading('hebrews', 1, 9).startsWith('Ἠγάπησας δικαιοσύνην καὶ ἐμίσησας ἀνομίαν·'));
assert.ok(reading('hebrews', 2, 1).endsWith('μή ποτε παραρρυῶμεν.'));
assert.ok(reading('hebrews', 2, 8).includes('οὐδὲν ἀφῆκεν αὐτῷ ἀνυπότακτον.'));
assert.ok(reading('hebrews', 2, 14).includes('κεκοινώνηκε σαρκὸς καὶ αἵματος'));
assert.ok(reading('hebrews', 3, 1).includes('τὸν ἀπόστολον καὶ ἀρχιερέα'));
assert.ok(reading('hebrews', 3, 9).endsWith('τεσσαράκοντα ἔτη·'));
assert.ok(reading('hebrews', 3, 13).includes('ἄχρις οὗ τὸ σήμερον καλεῖται'));
assert.ok(reading('hebrews', 4, 2).endsWith('μὴ συγκεκραμένους τῇ πίστει τοῖς ἀκούσασιν.'));
assert.ok(reading('hebrews', 4, 8).includes('αὐτοὺς Ἰησοῦς κατέπαυσεν'));
assert.ok(reading('hebrews', 4, 15).includes('συμπαθῆσαι ταῖς ἀσθενείαις ἡμῶν, πεπειραμένον'));
assert.ok(reading('hebrews', 4, 16).endsWith('χάριν εὕρωμεν εἰς εὔκαιρον βοήθειαν.'));
assert.ok(reading('hebrews', 5, 6).endsWith('ἱερεὺς εἰς τὸν αἰῶνα κατὰ τὴν τάξιν Μελχισεδέκ.'));
assert.ok(reading('hebrews', 5, 10).endsWith('ἀρχιερεὺς κατὰ τὴν τάξιν Μελχισεδέκ.'));
assert.ok(reading('hebrews', 6, 9).includes('τὰ κρείττονα καὶ ἐχόμενα σωτηρίας'));
assert.ok(reading('hebrews', 6, 14).includes('ἦ μὴν εὐλογῶν εὐλογήσω σε'));
assert.ok(reading('hebrews', 6, 20).endsWith('ἀρχιερεὺς γενόμενος εἰς τὸν αἰῶνα.'));
assert.ok(reading('hebrews', 7, 2).startsWith('ᾯ καὶ δεκάτην ἀπὸ πάντων'));
assert.ok(reading('hebrews', 7, 11).includes('τῆς Λευϊτικῆς ἱερωσύνης'));
assert.ok(reading('hebrews', 7, 25).includes('σῴζειν εἰς τὸ παντελὲς'));
assert.ok(reading('hebrews', 8, 6).includes('διαφορωτέρας τέτευχε λειτουργίας'));
assert.ok(reading('hebrews', 8, 11).startsWith('Καὶ οὐ μὴ διδάξουσιν'));
assert.ok(reading('hebrews', 8, 12).endsWith('καὶ τῶν ἀνομιῶν αὐτῶν οὐ μὴ μνησθῶ ἔτι.'));
assert.ok(reading('hebrews', 9, 4).includes('ἡ ῥάβδος Ἀαρὼν ἡ βλαστήσασα'));
assert.ok(reading('hebrews', 9, 13).includes('σποδὸς δαμάλεως ῥαντίζουσα'));
assert.ok(reading('hebrews', 9, 25).includes('εἰς τὰ Ἅγια κατ’ ἐνιαυτὸν'));
// Both Church editions place the washing at 10:23 and hospitality at 13:1.
assert.ok(reading('hebrews', 10, 22).endsWith('ἀπὸ συνειδήσεως πονηρᾶς,'));
assert.ok(reading('hebrews', 10, 23).startsWith('Καὶ λελουμένοι τὸ σῶμα ὕδατι καθαρῷ κατέχωμεν'));
assert.ok(reading('hebrews', 10, 34).includes('τοῖς δεσμοῖς μου συνεπαθήσατε'));
assert.ok(reading('hebrews', 10, 37).includes('μικρὸν ὅσον ὅσον,'));
assert.ok(reading('hebrews', 11, 1).startsWith('Ἔστι δὲ πίστις ἐλπιζομένων ὑπόστασις'));
assert.ok(reading('hebrews', 11, 21).endsWith('ἐπὶ τὸ ἄκρον τῆς ῥάβδου αὐτοῦ.'));
assert.ok(reading('hebrews', 11, 30).includes('τὰ τείχη Ἱεριχὼ ἔπεσε'));
assert.ok(reading('hebrews', 12, 4).startsWith('Οὔπω μέχρις αἵματος'));
assert.ok(reading('hebrews', 12, 15).includes('ῥίζα πικρίας'));
assert.ok(reading('hebrews', 12, 24).includes('αἵματι ῥαντισμοῦ'));
assert.equal(reading('hebrews', 13, 1), 'Ἡ φιλαδελφία μενέτω, τῆς φιλοξενίας μὴ ἐπιλανθάνεσθε·');
assert.equal(reading('hebrews', 13, 2), 'Διὰ ταύτης γὰρ ἔλαθόν τινες ξενίσαντες ἀγγέλους.');
assert.equal(reading('hebrews', 13, 25), 'Ἡ χάρις μετὰ πάντων ὑμῶν· ἀμήν.');
assert.deepEqual(books.find(b => b.id === 'james').chapters.map(c => c.verses.length), [27, 26, 18, 17, 20]);
// Myriobiblos and the Greek lectionary agree on αἰτείτω where the online transcription has αἰτήτω.
assert.ok(reading('james', 1, 5).includes('αἰτείτω παρὰ τοῦ διδόντος Θεοῦ πᾶσιν ἁπλῶς καὶ οὐκ ὀνειδίζοντος'));
assert.ok(reading('james', 1, 6).endsWith('ἀνεμιζομένῳ καὶ ῥιπιζομένῳ.'));
assert.ok(reading('james', 1, 21).includes('πᾶσαν ῥυπαρίαν καὶ περισσείαν κακίας'));
assert.ok(reading('james', 2, 2).endsWith('πτωχὸς ἐν ῥυπαρᾷ ἐσθῆτι,'));
assert.ok(reading('james', 2, 18).includes('δεῖξόν μοι τὴν πίστιν σου ἐκ τῶν ἔργων σου'));
assert.ok(reading('james', 2, 25).includes('Ῥαὰβ ἡ πόρνη'));
assert.ok(reading('james', 3, 1).endsWith('μεῖζον κρῖμα ληψόμεθα·'));
assert.ok(reading('james', 3, 17).includes('ἐπιεικής, εὐπειθής, μεστὴ ἐλέους'));
assert.ok(reading('james', 4, 5).includes('πρὸς φθόνον ἐπιποθεῖ τὸ πνεῦμα'));
assert.ok(reading('james', 4, 8).includes('καὶ ἐγγιεῖ ὑμῖν.'));
assert.ok(reading('james', 4, 17).endsWith('ἁμαρτία αὐτῷ ἐστιν.'));
assert.ok(reading('james', 5, 3).includes('τὰς σάρκας ὑμῶν. ὡς πῦρ ἐθησαυρίσατε'));
assert.ok(reading('james', 5, 12).endsWith('ἵνα μὴ εἰς ὑπόκρισιν πέσητε.'));
assert.ok(reading('james', 5, 14).includes('ἀλείψαντες αὐτὸν ἐλαίῳ ἐν τῷ ὀνόματι τοῦ Κυρίου'));
assert.ok(reading('james', 5, 20).endsWith('σώσει ψυχὴν ἐκ θανάτου καὶ καλύψει πλῆθος ἁμαρτιῶν.'));
assert.deepEqual(books.find(b => b.id === '1peter').chapters.map(c => c.verses.length), [25, 25, 22, 19, 14]);
assert.ok(reading('1peter', 1, 2).includes('ῥαντισμὸν αἵματος Ἰησοῦ Χριστοῦ'));
assert.ok(reading('1peter', 1, 10).includes('ἐξεζήτησαν καὶ ἐξηρεύνησαν'));
assert.ok(reading('1peter', 1, 16).endsWith('ἅγιοι γίνεσθε, ὅτι ἐγὼ ἅγιός εἰμι.'));
assert.ok(reading('1peter', 1, 17).includes('ἀπροσωπολήπτως'));
// In both Greek editions the stumbling stone phrase closes 2:7.
assert.ok(reading('1peter', 2, 7).endsWith('καὶ λίθος προσκόμματος καὶ πέτρα σκανδάλου.'));
assert.equal(reading('1peter', 2, 8), 'Οἳ προσκόπτουσι τῷ λόγῳ ἀπειθοῦντες, εἰς ὃ καὶ ἐτέθησαν.');
assert.ok(reading('1peter', 2, 12).endsWith('ἐν ἡμέρᾳ ἐπισκοπῆς.'));
assert.ok(reading('1peter', 2, 21).includes('Χριστὸς ἔπαθεν ὑπὲρ ὑμῶν, ὑμῖν'));
assert.ok(reading('1peter', 3, 7).includes('συγκληρονόμοι χάριτος ζωῆς'));
assert.ok(reading('1peter', 3, 15).endsWith('μετὰ πραΰτητος καὶ φόβου,'));
assert.ok(reading('1peter', 3, 21).includes('ἡμᾶς σῴζει βάπτισμα, οὐ σαρκὸς ἀπόθεσις ῥύπου'));
assert.ok(reading('1peter', 4, 3).endsWith('ἀθεμίτοις εἰδωλολατρίαις.'));
assert.ok(reading('1peter', 4, 11).includes('ἐξ ἰσχύος, ἧς χορηγεῖ ὁ Θεός'));
assert.ok(reading('1peter', 4, 15).endsWith('ἀλλοτριοεπίσκοπος·'));
assert.ok(reading('1peter', 5, 1).includes('ὁ συμπρεσβύτερος καὶ μάρτυς'));
assert.ok(reading('1peter', 5, 9).startsWith('ᾯ ἀντίστητε στερεοὶ τῇ πίστει'));
assert.ok(reading('1peter', 5, 14).endsWith('Εἰρήνη ὑμῖν πᾶσι τοῖς ἐν Χριστῷ Ἰησοῦ· ἀμήν.'));
assert.deepEqual(books.find(b => b.id === '2peter').chapters.map(c => c.verses.length), [21, 22, 18]);
assert.ok(reading('2peter', 1, 3).endsWith('διὰ δόξης καὶ ἀρετῆς,'));
assert.ok(reading('2peter', 1, 8).endsWith('ἐπίγνωσιν·'));
assert.ok(reading('2peter', 1, 9).startsWith('ᾯ γὰρ μὴ πάρεστι ταῦτα'));
assert.ok(reading('2peter', 1, 12).includes('οὐκ ἀμελήσω ἀεὶ ὑμᾶς'));
assert.ok(reading('2peter', 2, 4).includes('σειραῖς ζόφου'));
assert.ok(reading('2peter', 2, 8).includes('ἐγκατοικῶν ἐν αὐτοῖς,'));
assert.ok(reading('2peter', 2, 9).includes('ἐκ πειρασμοῦ ῥύεσθαι'));
assert.ok(reading('2peter', 2, 12).includes('φυσικὰ γεγενημένα εἰς ἅλωσιν'));
assert.ok(reading('2peter', 2, 15).includes('Βαλαὰμ τοῦ Βοσόρ'));
assert.ok(reading('2peter', 2, 21).includes('ἐπιγνοῦσιν ἐπιστρέψαι'));
assert.ok(reading('2peter', 2, 22).endsWith('εἰς κύλισμα βορβόρου.'));
assert.ok(reading('2peter', 3, 2).includes('προειρημένων ῥημάτων'));
assert.ok(reading('2peter', 3, 9).includes('ὥς τινες βραδυτῆτα ἡγοῦνται'));
// Keep the breathing and the unbroken word attested in Myriobiblos and Nicodemus.
assert.ok(reading('2peter', 3, 10).includes('ἐν ᾗ οὐρανοὶ ῥοιζηδὸν παρελεύσονται'));
assert.ok(reading('2peter', 3, 11).includes('δεῖ ὑπάρχειν ὑμᾶς'));
assert.ok(reading('2peter', 3, 18).endsWith('εἰς ἡμέραν αἰῶνος· ἀμήν.'));

assert.deepEqual(books.find(b => b.id === '1john').chapters.map(c => c.verses.length), [10, 29, 24, 21, 21]);
assert.ok(reading('1john', 1, 4).includes('ἡ χαρὰ ἡμῶν'));
assert.ok(reading('1john', 1, 5).startsWith('Καὶ αὕτη ἐστὶν ἡ ἐπαγγελία'));
assert.ok(reading('1john', 2, 11).includes('οὐκ οἶδε ποῦ ὑπάγει'));
assert.ok(reading('1john', 2, 13).includes('ἔγραψα ὑμῖν, παιδία'));
assert.ok(reading('1john', 2, 18).endsWith('ἐσχάτη ὥρα ἐστίν.'));
assert.ok(reading('1john', 3, 1).includes('ὁ κόσμος οὐ γινώσκει ἡμᾶς'));
assert.ok(reading('1john', 3, 2).includes('οὔπω ἐφανερώθη τί ἐσόμεθα'));
assert.ok(reading('1john', 4, 20).includes('ὃν ἑώρακε, τὸν Θεὸν ὃν οὐχ ἑώρακε'));
assert.ok(reading('1john', 5, 6).includes('ἐν τῷ ὕδατι καὶ τῷ αἵματι'));
// Apostoliki Diakonia places the introduction to the earthly witnesses in verse 7.
assert.ok(reading('1john', 5, 7).endsWith('οἱ τρεῖς ἕν εἰσι· καὶ τρεῖς εἰσιν οἱ μαρτυροῦντες ἐν τῇ γῇ,'));
assert.equal(reading('1john', 5, 8), 'Τὸ Πνεῦμα καὶ τὸ ὕδωρ καὶ τὸ αἷμα, καὶ οἱ τρεῖς εἰς τὸ ἕν εἰσιν.');
assert.ok(reading('1john', 5, 20).includes('ἵνα γινώσκωμεν τὸν ἀληθινόν'));

for (const [bookID, count] of [['2john', 13], ['3john', 15], ['jude', 25]]) {
  const chapter = books.find(b => b.id === bookID).chapters[0];
  assert.deepEqual(chapter.verses.map(v => v.number), Array.from({ length: count }, (_, i) => i + 1));
}
assert.ok(reading('2john', 1, 8).includes('μὴ ἀπολέσωμεν ἃ εἰργασάμεθα'));
assert.ok(reading('2john', 1, 9).includes('ὁ παραβαίνων'));
assert.ok(reading('2john', 1, 12).endsWith('ἵνα ἡ χαρὰ ἡμῶν ᾖ πεπληρωμένη.'));
assert.ok(reading('3john', 1, 8).includes('ὀφείλομεν ἀπολαμβάνειν'));
assert.ok(reading('3john', 1, 9).startsWith('Ἔγραψα τῇ ἐκκλησίᾳ'));
assert.equal(reading('3john', 1, 14), 'Ἐλπίζω δὲ εὐθέως ἰδεῖν σε, καὶ στόμα πρὸς στόμα λαλήσομεν.');
assert.equal(reading('3john', 1, 15), 'Εἰρήνη σοι. ἀσπάζονταί σε οἱ φίλοι. ἀσπάζου τοὺς φίλους κατ’ ὄνομα.');
assert.ok(reading('jude', 1, 4).includes('τὸν μόνον δεσπότην καὶ Κύριον'));
assert.ok(reading('jude', 1, 5).includes('ἐκ τῆς Αἰγύπτου'));
assert.ok(reading('jude', 1, 9).includes('περὶ τοῦ Μωσέως σώματος'));
assert.ok(reading('jude', 1, 17).includes('τῶν ῥημάτων'));
assert.ok(reading('jude', 1, 18).endsWith('τῶν ἀσεβειῶν.'));
assert.equal(reading('jude', 1, 22), 'Καὶ οὓς μὲν ἐλεεῖτε διακρινόμενοι,');
assert.ok(reading('jude', 1, 24).includes('φυλάξαι αὐτοὺς ἀπταίστους'));
assert.deepEqual(books.find(b => b.id === 'revelation').chapters.map(c => c.verses.length),
  [20, 29, 22, 11, 14, 17, 17, 13, 21, 11, 19, 17, 18, 20, 9, 21, 18, 24, 21, 15, 27, 21]);
assert.ok(reading('revelation', 1, 8).includes('τὸ Α καὶ τὸ Ω'));
assert.ok(reading('revelation', 1, 11).endsWith('εἰς Φιλαδέλφειαν καὶ εἰς Λαοδίκειαν.'));
assert.ok(reading('revelation', 1, 18).endsWith('τοῦ θανάτου καὶ τοῦ ᾅδου.'));
assert.ok(reading('revelation', 2, 4).endsWith('ἀφῆκας.'));
assert.ok(reading('revelation', 2, 9).includes('ἀλλὰ πλούσιος εἶ· καὶ'));
assert.ok(reading('revelation', 2, 20).includes('Ἰεζάβελ, ἣ λέγει'));
assert.ok(reading('revelation', 3, 3).includes('γνώσῃ'));
assert.ok(reading('revelation', 3, 8).includes('θύραν ἀνεῳγμένην'));
assert.ok(reading('revelation', 3, 18).includes('κολλύριον ἵνα ἐγχρίσῃ'));
assert.ok(reading('revelation', 4, 1).includes('θύρα ἀνεῳγμένη'));
assert.ok(reading('revelation', 4, 5).includes('αἵ εἰσι τὰ ἑπτὰ πνεύματα'));
assert.ok(reading('revelation', 4, 8).includes('ἅγιος, ἅγιος, ἅγιος Κύριος'));
assert.ok(reading('revelation', 5, 2).includes('ἐν φωνῇ μεγάλῃ· τίς ἄξιός ἐστιν'));
assert.ok(reading('revelation', 5, 5).includes('ἡ ῥίζα Δαυΐδ'));
assert.ok(reading('revelation', 5, 9).includes('ἠγόρασας τῷ Θεῷ ἡμᾶς'));
assert.ok(reading('revelation', 5, 10).includes('ἐποίησας αὐτοὺς τῷ Θεῷ ἡμῶν'));
assert.ok(reading('revelation', 6, 1).endsWith('ὡς φωνὴ βροντῆς· ἔρχου.'));
assert.ok(reading('revelation', 6, 6).includes('τρεῖς χοίνικες κριθῆς'));
assert.ok(reading('revelation', 6, 8).includes('ὁ ᾅδης ἠκολούθει μετ’ αὐτοῦ· καὶ ἐδόθη αὐτῷ'));
assert.ok(reading('revelation', 6, 8).includes('ἐν ῥομφαίᾳ'));
assert.ok(reading('revelation', 6, 13).includes('συκῆ βάλλουσα'));
assert.ok(reading('revelation', 7, 3).includes('ἄχρις οὗ σφραγίσωμεν'));
assert.ok(reading('revelation', 7, 5).includes('φυλῆς Ῥουβὴν'));
assert.ok(reading('revelation', 7, 8).includes('φυλῆς Βενιαμὶν'));
assert.ok(reading('revelation', 7, 17).includes('ποιμανεῖ αὐτούς'));
assert.ok(reading('revelation', 8, 3).includes('ἵνα δώσῃ'));
assert.ok(reading('revelation', 8, 9).endsWith('πλοίων διεφθάρη.'));
assert.ok(reading('revelation', 8, 12).includes('μὴ φανῇ ἡ ἡμέρα'));
assert.ok(reading('revelation', 8, 13).includes('ἑνὸς ἀετοῦ'));
assert.ok(reading('revelation', 9, 4).includes('ἵνα μὴ ἀδικήσωσι'));
assert.ok(reading('revelation', 9, 16).includes('δύο μυριάδες μυριάδων'));
assert.ok(reading('revelation', 9, 21).includes('φαρμακειῶν'));
assert.ok(reading('revelation', 10, 4).endsWith('καὶ μὴ αὐτὰ γράψῃς.'));
assert.ok(reading('revelation', 10, 8).includes('πάλιν λαλοῦσα'));
assert.ok(reading('revelation', 10, 9).includes('δοῦναί μοι τὸ βιβλιδάριον.'));
assert.ok(reading('revelation', 11, 1).includes('ὅμοιος ῥάβδῳ'));
assert.ok(reading('revelation', 11, 4).endsWith('τῆς γῆς ἑστῶσαι.'));
assert.ok(reading('revelation', 11, 10).includes('εὐφρανθήσονται'));
assert.ok(reading('revelation', 11, 16).includes('οἳ κάθηνται'));
assert.ok(reading('revelation', 11, 18).includes('ὁ καιρὸς τῶν ἐθνῶν κριθῆναι'));
assert.ok(reading('revelation', 11, 18).endsWith('τοὺς διαφθείροντας τὴν γῆν.'));
assert.ok(reading('revelation', 12, 5).includes('υἱὸν ἄρρενα'));
assert.ok(reading('revelation', 12, 5).includes('ἐν ῥάβδῳ σιδηρᾷ'));
assert.ok(reading('revelation', 12, 10).includes('ὁ κατήγορος τῶν ἀδελφῶν'));
assert.ok(reading('revelation', 12, 13).endsWith('ἔτεκε τὸν ἄρρενα.'));
assert.ok(reading('revelation', 12, 14).includes('ὅπως τρέφηται'));
assert.ok(reading('revelation', 12, 17).endsWith('τὴν μαρτυρίαν Ἰησοῦ.'));
assert.ok(reading('revelation', 13, 1).startsWith('Καὶ ἐστάθην ἐπὶ τὴν ἄμμον τῆς θαλάσσης·'));
assert.ok(reading('revelation', 13, 4).includes('δεδωκότι'));
assert.ok(reading('revelation', 13, 8).includes('ὧν οὐ γέγραπται'));
assert.ok(reading('revelation', 13, 10).includes('ἐν μαχαίρᾳ ἀποκτέννει'));
assert.ok(reading('revelation', 13, 13).includes('καταβαίνῃ'));
assert.ok(reading('revelation', 13, 16).includes('ἵνα δώσωσιν'));
assert.ok(reading('revelation', 13, 18).startsWith('Ὧδε ἡ σοφία'));
assert.ok(reading('revelation', 13, 18).endsWith('χξςʹ.'));
assert.ok(reading('revelation', 14, 3).includes('ᾄδουσιν'));
assert.ok(reading('revelation', 14, 8).endsWith('πεπότικε πάντα ἔθνη.'));
assert.ok(reading('revelation', 14, 12).startsWith('Ὧδε ἡ ὑπομονὴ'));
assert.ok(reading('revelation', 14, 18).includes('κραυγῇ μεγάλῃ'));
assert.ok(reading('revelation', 14, 18).includes('ἤκμασεν ἡ σταφυλὴ'));
assert.ok(reading('revelation', 15, 3).includes('ᾄδουσι'));
assert.ok(reading('revelation', 15, 6).includes('οἳ ἦσαν'));
assert.ok(reading('revelation', 15, 8).endsWith('ἐκ τῆς δυνάμεως αὐτοῦ·'));
assert.ok(reading('revelation', 15, 9).startsWith('Καὶ οὐδεὶς ἐδύνατο εἰσελθεῖν'));
assert.ok(reading('revelation', 16, 1).includes('ὑπάγετε καὶ ἐκχέατε'));
assert.ok(reading('revelation', 16, 15).startsWith('Ἰδοὺ ἔρχομαι ὡς κλέπτης'));
assert.ok(reading('revelation', 16, 16).endsWith('Ἑβραϊστὶ Ἁρμαγεδών.'));
assert.ok(reading('revelation', 16, 21).endsWith('ἡ πληγὴ αὕτη σφόδρα.'));
assert.ok(reading('revelation', 17, 1).includes('δείξω σοι τὸ κρῖμα'));
assert.ok(reading('revelation', 17, 8).includes('θαυμάσονται οἱ κατοικοῦντες'));
assert.ok(reading('revelation', 17, 8).includes('ὧν οὐ γέγραπται τὸ ὄνομα'));
assert.ok(reading('revelation', 17, 9).startsWith('Ὧδε'));
assert.ok(reading('revelation', 18, 4).includes('συγκοινωνήσητε'));
assert.ok(reading('revelation', 18, 11).includes('κλαύσουσι καὶ πενθήσουσιν'));
assert.ok(reading('revelation', 18, 13).includes('ἵππων καὶ ῥεδῶν'));
assert.ok(reading('revelation', 18, 16).endsWith('ὅτι μιᾷ ὥρᾳ ἠρημώθη ὁ τοσοῦτος πλοῦτος.'));
assert.ok(reading('revelation', 18, 17).startsWith('Καὶ πᾶς κυβερνήτης'));
assert.ok(reading('revelation', 18, 23).includes('ἐν τῇ φαρμακείᾳ σου'));
assert.ok(reading('revelation', 18, 24).startsWith('Καὶ ἐν αὐτῇ αἵματα προφητῶν'));
assert.ok(reading('revelation', 19, 2).includes('ἥτις διέφθειρε τὴν γῆν'));
assert.ok(reading('revelation', 19, 4).includes('τὰ τέσσαρα ζῷα'));
assert.ok(reading('revelation', 19, 7).includes('ἀγαλλιώμεθα'));
assert.ok(reading('revelation', 19, 15).includes('ῥομφαία ὀξεῖα δίστομος, ἵνα ἐν αὐτῇ πατάσσῃ τὰ ἔθνη'));
assert.ok(reading('revelation', 20, 2).includes('τὸν ὄφιν τὸν ἀρχαῖον'));
assert.ok(reading('revelation', 20, 4).includes('ἐκάθησαν'));
for (const n of [13, 14]) assert.ok(reading('revelation', 20, n).includes('ὁ ᾅδης'));
assert.ok(reading('revelation', 21, 6).includes('ἐγὼ τὸ Α καὶ τὸ Ω'));
assert.ok(reading('revelation', 21, 18).includes('ἐνδόμησις'));
assert.ok(reading('revelation', 22, 5).includes('φωτιεῖ'));
assert.ok(reading('revelation', 22, 11).includes('ῥυπαρὸς ῥυπαρευθήτω'));
assert.ok(reading('revelation', 22, 13).startsWith('Ἐγὼ τὸ Α καὶ τὸ Ω'));
assert.ok(reading('revelation', 22, 14).startsWith('Μακάριοι οἱ ποιοῦντες τὰς ἐντολὰς αὐτοῦ'));
assert.ok(reading('revelation', 22, 19).includes('ἀπὸ τοῦ ξύλου τῆς ζωῆς'));
assert.ok(reading('revelation', 22, 20).endsWith('ναὶ ἔρχου, Κύριε Ἰησοῦ.'));
assert.equal(reading('revelation', 22, 21), 'Ἡ χάρις τοῦ Κυρίου Ἰησοῦ Χριστοῦ μετὰ πάντων τῶν ἁγίων· ἀμήν.');

// Use the reader's Swift decoder and numbering guard, including mismatched live editions.
const run = spawnSync('swift', ['-module-cache-path', '/tmp/klimax-scripture-study-modules', '-'], {
  encoding: 'utf8',
  input: fs.readFileSync('Klimax/ScriptureModels.swift', 'utf8') + '\n' + String.raw`
let data = try Data(contentsOf: URL(fileURLWithPath: "Klimax/scripture-study.json"))
let studies = try JSONDecoder().decode([ScriptureStudy].self, from: data)
let scripture = try Data(contentsOf: URL(fileURLWithPath: "Klimax/scripture.json"))
let bundled = try JSONDecoder().decode(Bible.self, from: scripture)
let books = bundled.testaments.flatMap { $0.books }
// Exercise the exact same merge used for both cached and online editions.
var stale = bundled
var updated = bundled
var count = 0
for (t, testament) in bundled.testaments.enumerated() {
    for (b, book) in testament.books.enumerated() {
        for (c, chapter) in book.chapters.enumerated() {
            for (v, verse) in chapter.verses.enumerated() {
                guard let old = verse.replaces else { continue }
                precondition(old != verse.ancient && !verse.ancient.isEmpty)
                stale.testaments[t].books[b].chapters[c].verses[v].ancient = old
                updated.testaments[t].books[b].chapters[c].verses[v].ancient = "New edition"
                count += 1
            }
        }
    }
}
precondition(count > 0)
let nt = bundled.testaments.firstIndex { $0.id == "nt" }!
// Offline readers may still have the corrections bundled in a previous release.
let john = bundled.testaments[nt].books.firstIndex { $0.id == "john" }!
var cached = bundled
for (chapter, verse) in [(7, 39), (19, 35)] {
    let passage = bundled.testaments[nt].books[john].chapters[chapter - 1].verses[verse - 1]
    let earlier = passage.previousCorrection!
    precondition(earlier != passage.ancient && earlier != passage.replaces)
    cached.testaments[nt].books[john].chapters[chapter - 1].verses[verse - 1].ancient = earlier
}
cached.applyCorrections(from: bundled)
precondition(cached == bundled)
// Leave both sides of a moved phrase alone if either verse has been edited.
for (bookID, chapter, first) in [
    ("1cor", 3, 2), ("1cor", 8, 1), ("1cor", 11, 23), ("1cor", 14, 33),
    ("1cor", 16, 10), ("2cor", 5, 14), ("2cor", 11, 8), ("ephesians", 1, 10),
    ("philippians", 3, 13), ("1tim", 3, 4), ("1tim", 6, 2),
    ("hebrews", 10, 22), ("hebrews", 13, 1), ("1peter", 2, 7), ("1john", 5, 7),
    ("revelation", 18, 16)
] {
    let cor = bundled.testaments[nt].books.firstIndex { $0.id == bookID }!
    let pair = (first - 1)...first
    for i in pair {
        var partial = bundled
        partial.testaments[nt].books[cor].chapters[chapter - 1] = stale.testaments[nt].books[cor].chapters[chapter - 1]
        partial.testaments[nt].books[cor].chapters[chapter - 1].verses[i].ancient = "New edition"
        let before = partial.testaments[nt].books[cor].chapters[chapter - 1].verses[pair]
        partial.applyCorrections(from: bundled)
        precondition(partial.testaments[nt].books[cor].chapters[chapter - 1].verses[pair] == before)
    }
}
// The Church edition combines or separates verses at these chapter endings.
for (bookID, chapter, oldNumbers) in [("2cor", 13, [12, 13, 14]), ("3john", 1, [14]), ("revelation", 15, [8])] {
    let b = bundled.testaments[nt].books.firstIndex { $0.id == bookID }!
    let c = chapter - 1
    let current = bundled.testaments[nt].books[b].chapters[c]
    let ending = current.replacesEnding!
    precondition(ending.map(\.number) == oldNumbers)
    let start = oldNumbers[0] - 1
    var legacy = current
    legacy.verses.replaceSubrange(start..., with: ending)
    legacy.replacesEnding = nil
    for i in start..<legacy.verses.count {
        var edited = bundled
        var changed = legacy
        changed.verses[i].ancient = "New edition"
        edited.testaments[nt].books[b].chapters[c] = changed
        edited.applyCorrections(from: bundled)
        precondition(edited.testaments[nt].books[b].chapters[c] == changed)
    }
    var refreshed = bundled
    legacy.verses[0].ancient = "Other edit"
    refreshed.testaments[nt].books[b].chapters[c] = legacy
    refreshed.applyCorrections(from: bundled)
    let migrated = refreshed.testaments[nt].books[b].chapters[c]
    precondition(migrated.verses[0].ancient == "Other edit")
    precondition(migrated.verses[start...] == current.verses[start...])
    let once = refreshed
    refreshed.applyCorrections(from: bundled)
    precondition(refreshed == once)
    stale.testaments[nt].books[b].chapters[c].verses.replaceSubrange(start..., with: ending)
}
// The combined legacy ending of Revelation makes this complete edition one verse shorter.
precondition(stale.verseCount == bundled.verseCount - 1)
precondition(stale.correctedForRefresh(from: bundled, replacing: bundled) == bundled)
var incomplete = stale
incomplete.testaments[nt].books[0].chapters[0].verses.removeLast()
precondition(incomplete.correctedForRefresh(from: bundled, replacing: bundled) == nil)
var shifted = bundled
let missing = shifted.testaments[nt].books[0].chapters[0].verses.removeLast()
shifted.testaments[nt].books[0].chapters[1].verses.append(missing)
precondition(shifted.verseCount == bundled.verseCount)
precondition(shifted.correctedForRefresh(from: bundled, replacing: bundled) == nil)
var blank = bundled
blank.testaments[0].books[0].chapters[0].verses[0].ancient = "  \n"
precondition(blank.correctedForRefresh(from: bundled, replacing: bundled) == nil)
var duplicate = bundled
duplicate.testaments[nt].books[0].chapters[0].verses[1].number = 1
precondition(duplicate.correctedForRefresh(from: bundled, replacing: bundled) == nil)
let empty = Bible(version: "empty", testaments: [])
precondition(empty.correctedForRefresh(from: nil, replacing: nil) == nil)
let expected = updated
updated.applyCorrections(from: bundled)
precondition(updated == expected)
print("\(count) corrections restored, later editorial changes preserved")
for study in studies {
    guard let book = books.first(where: { $0.id == study.bookID }),
          var chapter = book.chapters.first(where: { $0.number == study.chapter })
    else { fatalError("Missing chapter for \(study.bookID) \(study.chapter)") }
    let verses = chapter.verses
    precondition(study.covers(chapter))
    chapter.verses[0].number = 2
    precondition(!study.covers(chapter))
    chapter.verses = Array(verses.dropLast())
    precondition(!study.covers(chapter))
    chapter.verses = verses + [Verse(number: verses.count + 1, ancient: "")]
    precondition(!study.covers(chapter))
}
print("Swift study decoding and numbering guards passed")
`
});
assert.equal(run.status, 0, run.stderr || run.stdout);
console.log(run.stdout.trim());
