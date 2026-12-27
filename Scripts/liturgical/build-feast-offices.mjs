// Import only the traditional Greek column. Input is a local source directory,
// containing YYYYMMDD-code.html from the service URLs recorded in the output.
// Never substitute a different year's dated service when an input is missing.
import { proofreadLine, proofreadPassion } from "./proofread-greek.mjs";
import { readFileSync, writeFileSync } from "node:fs";
import { octoberDoxology } from "./october-doxology.mjs";
import { join } from "node:path";
import assert from "node:assert/strict";
import { parseGreekColumn, searchKey, hasPaschalOpening } from "./greek-office.mjs";
import { annotateOfficeVoices } from "./office-voices.mjs";

const directory = process.argv[2];
assert(directory, "Usage: node Scripts/liturgical/build-feast-offices.mjs SOURCE_DIRECTORY");
const data = new URL("../../Klimax/LiturgicalData/", import.meta.url);
const corpusURL = new URL("sunday-offices-2026.json", data);
const corpus = JSON.parse(readFileSync(corpusURL));
corpus.strings = corpus.strings.map(proofreadLine);
const byDate = new Map(corpus.entries.map(day => [day.date, day]));
const prayerBook = JSON.parse(readFileSync(new URL("../prayers.json", data)));
const prayers = new Map(prayerBook.categories.flatMap(c => c.prayers.map(p => [p.id, p])));
const fixed = byDate.get("2026-04-04").orthros.body.slice(0, 130).map(id => corpus.strings[id]);
assert(fixed[0].includes("Ὄρθρου") && fixed.at(-1).includes("Ἀμ"));
const officeIDs = new Map(corpus.strings.map((s,i) => [s,i]));
function intern(ids, strings, line) {
  line = proofreadLine(line);
  if (!ids.has(line)) { ids.set(line, strings.length); strings.push(line); }
  return ids.get(line);
}
function install(date, kind, code, title, lines, sourceDate = date) {
  assert(lines.length > 140);
  byDate.get(date)[kind] = {code, source_date:sourceDate, title,
    body:lines.map(line => intern(officeIDs, corpus.strings, line))};
}
function source(spec) {
  const [date, code] = spec.split("-");
  return "https://digitalchantstand.goarch.org/goa/dcs/h/s/" +
    [date.slice(0,4), date.slice(4,6), date.slice(6), code, "gr-en/index.html"].join("/");
}
function read(spec) {
  const lines = parseGreekColumn(readFileSync(join(directory, spec + ".html"), "utf8"));
  assert(lines.length >= 30, "Empty or partial service " + spec);
  return lines;
}

// Diptychs 2026, printed p.170. The DCS composite starts with the words
// of Mt 26:2 and its fifth fragment stops at 27:2. Finish from the bundled
// Greek NT. Guard both ends so a later corrected edition cannot double them.
const bible = JSON.parse(readFileSync(new URL("../scripture.json", data)));
const matthew = bible.testaments.at(-1).books[0];
assert.equal(matthew.titleEnglish.includes("Matthew"), true);
function supper(lines) {
  const head = lines.findIndex(s => s.startsWith("@h:") && s.includes("26:1 – 20"));
  if (head < 0 && lines.some(s => s.startsWith("@h:") && s.includes("26:40–27:5"))) return lines;
  assert(head > 0 && lines[head+1].includes("οἴδατε") && lines[head+5].endsWith("ἡγεμόνι."));
  const ending = matthew.chapters.find(c => c.number === 27).verses
    .filter(v => v.number >= 3 && v.number <= 5).map(v => v.ancient).join(" ")
    .replace("απεστρεψεν","ἀπέστρεψεν").replace("οψει","ὄψει").replace("πρεσβυτέροις Λέγων","πρεσβυτέροις, λέγων").replace("ὄψει Καὶ","ὄψει. Καὶ");
  assert(ending.includes("ἀπήγξατο"));
  lines[head] = "@h:Ματθ. 26:2–20 · Ιω. 13:3–17 · Ματθ. 26:21–39 · Λουκ. 22:43–44 · Ματθ. 26:40–27:5";
  lines[head+5] += " " + ending;
  return lines;
}
// DCS provides an expandable memorial *if allowed and needed*. On feasts of
// the Lord and the Theotokos, and from Lazarus Saturday through Thomas Sunday,
// omit that optional panel. Retain the actual dismissal and the prayers for
// the departed within the anaphora. See the diocesan ruling in the audit.
function withoutOptionalMemorial(lines) {
  const start = lines.findIndex(t => searchKey(t) === "h το μνημοσυνον");
  if (start < 0) return lines;
  assert.equal(searchKey(lines[start + 1]), "r ει εξεστι και δει");
  const end = lines.findIndex((t, i) => i > start && searchKey(t).includes("αιωνια η μνημη"));
  assert(end === start + 41 && end + 1 < lines.length);
  return lines.slice(0, start).concat(lines.slice(end + 1));
}

for (const date of ["2026-01-05", "2026-04-09", "2026-04-11", "2026-12-24"]) {
  const service = byDate.get(date).vespers;
  let lines = service.body.map(i => corpus.strings[i]);
  // Older editions included the petitions a second time after a direction
  // to omit them. Require a verbatim earlier copy before removing anything.
  const start = lines.findIndex(t => searchKey(t).includes("λεχθεντα και προτερον"));
  if (start >= 0) {
    const end = lines.findIndex((t, i) => i > start && searchKey(t).includes("την ενοτητα τησ πιστεωσ"));
    const repeated = lines.slice(start + 1, end);
    assert(repeated.length === 16 && lines.some((_, i) =>
      i + repeated.length <= start && repeated.every((t, j) => t === lines[i + j])));
    lines.splice(start, end - start);
  }
  lines = withoutOptionalMemorial(lines);
  service.body = lines.map(t => intern(officeIDs, corpus.strings, t));
}
const thursday = byDate.get("2026-04-09").vespers;
install("2026-04-09", "vespers", "vl", thursday.title, supper(thursday.body.map(i=>corpus.strings[i])));
for (const day of corpus.entries) {
  const o = day.orthros;
  const lines = o.body.map(i => corpus.strings[i]);
  if (hasPaschalOpening(lines.slice(fixed.length)) && fixed.every((s,i)=>s===lines[i])) {
    o.body = o.body.slice(fixed.length);
  }
}
// An evening Matins belongs to the following liturgical date in the
// Horologion. Civil evening shortcuts in the calendar remain unchanged.
for (let i=10;i>=6;i--) {
  const key = "2026-04-" + String(i).padStart(2,"0");
  const prior = byDate.get("2026-04-0"+(i-1)).orthros;
  if (prior.code === "em" && prior.source_date === "2026-04-0"+(i-1)) byDate.get(key).orthros = prior;
}
// The complete blessing also follows the Liturgy. End Matins before it.
function matinsOfLights(lines) {
  const i = lines.findIndex(t => searchKey(t) === "h του μεγαλου αγιασμου");
  if (i < 0) return lines;
  assert(i > 145 && searchKey(lines[i-1]) === "h ακολουθια");
  return lines.slice(0, i-1);
}
const lights = byDate.get("2026-01-06").orthros;
lights.body = lights.body.slice(0,matinsOfLights(lights.body.map(i=>corpus.strings[i])).length);
const passionMatins = byDate.get("2026-04-10").orthros;
passionMatins.body = proofreadPassion(passionMatins.body.map(i => corpus.strings[i]))
  .map(line => intern(officeIDs, corpus.strings, line));
const passion = prayers.get("orthodox-prayer-book-megali-paraskevi-epitafios");
install("2026-04-11","orthros","em3",passion.titleGreek,passion.body,"2026-04-10");
// Keep only the Triodion readings for Palm Sunday 2026, never April 25's saints.
const palm = read("20270425-ma3");
const start = palm.findIndex(s=>searchKey(s)==="h του μηναιου");
const end = palm.findIndex((s,i)=>i>start && searchKey(s)==="h του τριωδιου");
assert(start>0 && end>start);
palm.splice(start,end-start);
install("2026-04-05","orthros","ma3","Κυριακή των Βαΐων",fixed.concat(palm));
byDate.get("2026-04-05").orthros.source_excerpt = {
  url:source("20270425-ma3"), section:"Triodion, Palm Sunday. Dated Menaion excluded."
};
install("2026-12-31","vespers","ve","Εσπερινός της Περιτομής και του Μεγάλου Βασιλείου",read("20261231-ve"));

const strings=[], ids=new Map(), offices={};
const feastLiturgies = new Set([
  "nativity-liturgy", "nativity-vesperal", "holy-thursday", "holy-saturday", "paschal-liturgy",
  "2026-12-26-liturgy", "2027-01-01-liturgy", "2027-01-05-vesperal", "2027-01-06-liturgy",
  "2027-02-02-liturgy", "2027-03-25-liturgy", "2027-06-10-liturgy", "2027-06-20-liturgy",
  "2027-06-21-liturgy"
]);
function add(id, specs, lines, libraryTitle) {
  const paschalPeriod = id >= "2027-04-24" && id < "2027-05-10";
  if (feastLiturgies.has(id) || paschalPeriod) lines = withoutOptionalMemorial(lines);
  assert(!offices[id] && lines.length>=30 && lines.every(s=>s.trim().length));
  const sources = specs.map(s => s.startsWith("https://") ? s : source(s));
  offices[id] = { sources, libraryTitle, body: lines.map(line => intern(ids,strings,line)) };
}
// These texts follow the movable or fixed feast itself. No dated synaxarion,
// weekday, year or commemorations transferred from another civil year.
function common(id, title, ...specs) {
  const lines = specs.flatMap(read);
  assert(!lines.some(s => /202[67]|του αυτου μηνοσ|μετατιθεται η μνημη/.test(searchKey(s))), id);
  if (id === "holy-thursday") supper(lines);
  add(id,specs,lines,title);
}
// The weekday eve uses Basil, followed by Chrysostom on the feast.
// Store only the service, without the 2026 weekday cover, for that order.
function nativity(id, title, code) {
  const day = byDate.get("2026-12-25");
  const lines = code === "ma3" ? day.orthros.body.map(i=>corpus.strings[i]) : read("20261225-li");
  const text = code === "ma3" ? lines : lines.slice(lines.indexOf("…")+1);
  assert(!text.some(t => /2026|τη παρασκευη τησ 25ησ/.test(searchKey(t))));
  add(id,["20261225-"+code],text,title);
}
nativity("nativity-matins","Όρθρος των Χριστουγέννων","ma3");
nativity("nativity-liturgy","Χριστούγεννα · Θεία Λειτουργία Ιωάννου του Χρυσοστόμου","li");
const nativityEve = byDate.get("2026-12-24").vespers;
assert(nativityEve.code === "vl2");
add("nativity-vesperal",["20261224-vl2"],nativityEve.body.map(i=>corpus.strings[i]),
    "Παραμονή Χριστουγέννων · Εσπερινός και Θεία Λειτουργία Μεγάλου Βασιλείου");
common("nativity-hours","Μεγάλες Ώρες των Χριστουγέννων","20261224-gh");
common("nativity-vigil","Μέγα Απόδειπνο και Λιτή των Χριστουγέννων","20261224-co7");
for (const [spec, id, title] of [
  ["20270101-li", "new-year-doxology", "Δοξολογία της Πρωτοχρονιάς"],
  ["20270325-li", "march-doxology", "Δοξολογία της 25ης Μαρτίου"]
]) {
  const lines = read(spec);
  const start = lines.findIndex(t=>searchKey(t)==="h δοξολογια");
  assert(start>300);
  add(id,[spec],lines.slice(start),title);
}
const protection = byDate.get("2026-10-28").orthros.body.map(i=>corpus.strings[i]);
const hymn = protection.find(s=>searchKey(s).includes("τησ σκεπησ σου παρθενε ανυμνουμεν"));
const kontakion = corpus.strings.find(s=>searchKey(s).startsWith("τη υπερμαχω στρατηγω") && s.length>120);
const opening = protection.find(s=>searchKey(s).includes("δοξα σοι τω δειξαντι το φωσ δοξα εν υψιστοισ"));
assert(hymn && kontakion && opening);
add("october-doxology",["https://psaltiri.gr/media.php?file=4568&download=1#page=272"],
    octoberDoxology(hymn,kontakion,opening),"Δοξολογία της 28ης Οκτωβρίου · Διάταξη");
common("lights-hours","Μεγάλες Ώρες των Θεοφανείων","20270105-gh");
common("lights-water","Μέγας Αγιασμός των Θεοφανείων","20270106-h92");
common("lights-eve-water","Μέγας Αγιασμός της παραμονής των Θεοφανείων","20270105-h92");
for (let i=0;i<4;i++) {
  common("canon-"+i,["Καθαρά Δευτέρα","Καθαρά Τρίτη","Καθαρά Τετάρτη","Καθαρά Πέμπτη"][i]+" · Μέγα Απόδειπνο με τον Μεγάλο Κανόνα","202703"+(15+i)+"-co");
  const name=["Μεγάλη Δευτέρα","Μεγάλη Τρίτη","Μεγάλη Τετάρτη","Μεγάλη Πέμπτη"][i];
  const prefix="202704"+(26+i)+"-";
  common("hours-"+i,name+" · Ώρες και Τυπικά",prefix+"h1",prefix+"h36",prefix+"h9");
  if(i<3) common("compline-"+i,name+" · "+(i===2?"Μικρό":"Μέγα")+" Απόδειπνο",prefix+"co");
}
common("great-canon","Μικρό Απόδειπνο και Μέγας Κανόνας","20270414-co");
common("akathist","Μικρό Απόδειπνο και Ακάθιστος Ύμνος","20270416-co");
common("lazarus-compline","Μικρό Απόδειπνο με τον Κανόνα του Λαζάρου","20270423-co");
common("palms-compline","Μικρό Απόδειπνο του Σαββάτου του Λαζάρου","20270424-co");
for (let i=0;i<3;i++) {
  common("presanctified-"+i, ["Μεγάλη Δευτέρα","Μεγάλη Τρίτη","Μεγάλη Τετάρτη"][i]+" · Προηγιασμένα", "202704"+(26+i)+"-pl1");
}
common("holy-thursday","Μεγάλη Πέμπτη · Εσπερινός και Θεία Λειτουργία","20270429-vl");
common("holy-saturday","Μεγάλο Σάββατο · Εσπερινός και Θεία Λειτουργία","20270501-vl");
common("kneeling","Εσπερινός της Γονυκλισίας","20270620-ve");
common("before-pascha","Μεγάλο Σάββατο · Παννυχίδα πριν από την Ανάσταση","20270501-co1");
common("paschal-hours","Ώρες του Πάσχα","20270502-h13");
common("paschal-compline","Απόδειπνο του Πάσχα","20270502-co6");
common("paschal-liturgy","Πασχαλινή Θεία Λειτουργία","20270502-li");

// Dated editions only. The date in the key prevents accidental reuse in a
// different civil year (especially when a saint's commemoration is moved).
const dated = {
  "20261226":"li",
  "20270103":"ma li", "20270110":"ma li", "20270129":"ve", "20270130":"ma3 li",
  "20270101": "ma3 li", "20270105":"ma vl2", "20270106":"ma3 li ve",
  "20270107":"ma li", "20270201":"ve2", "20270202":"ma3 li",
  "20270221":"ma li", "20270228":"ma li", "20270306":"ma3 li",
  "20270307":"ma li", "20270313":"ma li", "20270314":"ma li ve",
  "20270317":"pl1", "20270319":"pl1", "20270320":"ma3 li",
  "20270321":"ma li", "20270324":"ve2", "20270325":"ma3 li ve",
  "20270326":"pl1", "20270328":"ma li", "20270331":"pl1",
  "20270402":"pl1","20270404":"ma li","20270407":"pl1","20270409":"pl1","20270411":"ma li",
  "20270414":"pl1","20270415":"ma3 pl1","20270416":"pl1","20270417":"ma3 li",
  "20270418":"ma li","20270421":"pl1","20270423":"pl1",
  "20270424":"ma3 li ve","20270425":"ma3 li ve",

  "20270502":"ma3 ve","20270503":"ma3 li ve",
  "20270504":"ma li ve","20270505":"ma3 li ve","20270506":"ma3 li ve",
  "20270507":"ma3 li ve2","20270508":"ma3 li ve2","20270509":"ma3 li",
  "20270516":"ma li","20270523":"ma li","20270525":"ve","20270526":"ma3 li","20270530":"ma li",
  "20270606":"ma li","20270608":"ve","20270609":"ma3 li ve2","20270610":"ma3 li","20270613":"ma li",
  "20270619":"ma3 li ve2","20270620":"ma3 li","20270621":"ma3 li",
  "20270623":"ve2","20270624":"ma3 li","20270627":"ma li","20270628":"ve","20270629":"ma3 li ve", "20270630":"ma li"
};
for(const [compact, codes] of Object.entries(dated)) {
  const date=compact.replace(/(....)(..)(..)/,"$1-$2-$3");
  for(const code of codes.split(" ")) {
    const spec = compact+"-"+code;
    let lines=read(spec);
    if (code.startsWith("ma") && !hasPaschalOpening(lines)) {
      const divider=lines.slice(0,12).indexOf("…");
      if(divider>=0) lines=lines.slice(divider+1);
      assert(!lines.slice(0,130).some(t=>searchKey(t).includes("εξαψαλμοσ")),spec);
      lines=fixed.concat(lines);
    }
    if (spec==="20270101-li" || spec==="20270325-li") {
      const cut = lines.findIndex(t=>searchKey(t)==="h δοξολογια");
      assert(cut>300);
      lines=lines.slice(0,cut);
    }
    if (spec==="20270106-ma3") lines=matinsOfLights(lines);
    const type = {ma3:"matins",ma:"matins",ve:"vespers",ve2:"vespers",vl:"vesperal",vl2:"vesperal",li:"liturgy",pl1:"presanctified"}[code];
    assert(type && lines.length>145, spec);
    add(date+"-"+type,[spec],lines);
  }
}
// Keep the old corpus indices stable while correcting its mixed-language rubric.
corpus.strings = corpus.strings.map(t => t.replace("Liturgy - Variable Parts", "Μεταβλητά μέρη της Θείας Λειτουργίας")
  .replace("The procession of the canopied Epitaphion around the Sanctuary takes place.", "@r:Γίνεται η περιφορά του Επιταφίου γύρω από το ιερό Βήμα."));
annotateOfficeVoices(directory, { strings, offices }, corpus);
// This office is installed from the prayer book, including its paragraph cues.
byDate.get("2026-04-11").orthros.priestVoices = passion.priestVoices;
writeFileSync(corpusURL, JSON.stringify(corpus,null,2)+"\n");
writeFileSync(new URL("feast-offices.json",data),JSON.stringify({
  schema_version:1, status:"greek_service_texts_pending_full_collation", strings, offices
},null,2)+"\n");
console.log(Object.keys(offices).length,"offices,",strings.length,"distinct paragraphs");
