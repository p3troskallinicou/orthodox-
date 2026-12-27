// Run from the repository root. Pass the built .app directory for a packaging check.
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import { execFileSync } from 'node:child_process';

const read = path => readFileSync(path, 'utf8');
const pathFor = (root, language, table) => join(root, language + '.lproj', table + '.strings');
function load(language, table) {
  const file = pathFor('Klimax', language, table);
  const result = {};
  for (const line of read(file).split('\n')) {
    if (!line.trim() || line.trim().startsWith('//')) continue;
    const pair = line.match(/^("(?:[^"\\]|\\.)*")\s*=\s*("(?:[^"\\]|\\.)*");$/);
    assert.ok(pair, 'Malformed string in ' + file + ' ' + line);
    const [key, value] = pair.slice(1).map(s => JSON.parse(s));
    assert.ok(!Object.hasOwn(result, key), 'Duplicate key ' + key);
    assert.ok(value.trim(), 'Missing value for ' + key);
    result[key] = value;
  }
  return result;
}

const en = load('en', 'Localizable');
const el = load('el', 'Localizable');
const formats = s => s.match(/%(?:\d+\$)?(?:@|lld|ld|d|u|f|%)/g) ?? [];
// These controls were written with English source keys. They already render
// in English without a translation. Keep the older English table for later.
const controls = {
  Today: 'Σήμερα', 'Athos TV': 'Άθως TV', Prayer: 'Προσευχή', You: 'Προφίλ',
  Athos: 'Άθως', TV: 'Βίντεο', Audio: 'Ήχος', 'Athos Audio': 'Ομιλίες',
  'ATHOS AUDIO': 'ΟΜΙΛΙΕΣ', 'ATHOS TV': 'ΑΘΩΣ TV', Widgets: 'Widgets',
  '%lld widgets': '%lld μικροεφαρμογές', Goals: 'Στόχοι', 'goal streak': 'ημέρες συνέπειας'
};
for (const [key, value] of Object.entries(controls)) assert.equal(el[key], value);
assert.equal(el['Στόχοι'], 'Στόχοι');
assert.equal(en['Στόχοι'], 'Goals');
for (const table of [el, en]) assert.ok(!Object.hasOwn(table, 'Στόχοι & εργασίες'));
const intro = read('Klimax/AthosTVView.swift').split('private struct AthosTVPlaybackIntro: View')[1].split('private struct')[0];
assert.match(intro, /Image\("AthosTVWordmark"\)/);
assert.doesNotMatch(intro, /#if GREEK_ONLY/);
for (const key of Object.keys(en)) assert.deepEqual(formats(en[key]), formats(key), 'English format mismatch in ' + key);
for (const key of Object.keys(el)) {
  if (!/[a-zA-Z]{2}/.test(key)) assert.equal(el[key], key, 'Keep original Greek labels');
  if (!Object.hasOwn(controls, key)) assert.ok(en[key], 'Missing English source for ' + key);
  assert.deepEqual(formats(el[key]), formats(key), 'Greek format mismatch in ' + key);
  if (key.includes('YouTube')) assert.ok(el[key].includes('YouTube'), 'Preserve the YouTube brand in ' + key);
  // Today keeps its standalone Widgets title in English.
  if (key !== 'Widgets') {
    assert.doesNotMatch(el[key].replace(/Άθως TV|ΑΘΩΣ TV/g, ''), /\b(Today|You|Prayer|Athos|Audio|TV|Widgets?)\b/i, 'Check ' + key);
  }
}
for (const key of ['Γλώσσα', 'Λόγος', 'Καλώς ήρθες', 'Κεφάλαιο %lld',
                   'Νηστειοδρόμιο', 'Ειδοποιήσεις', 'Υποστήριξη', 'Άγιοι', 'Προσευχή']) {
  assert.ok(en[key] && en[key] !== key, 'Missing English label for ' + key);
}
const prayerGroups = JSON.parse(read('Klimax/prayers.json')).categories;
for (const category of prayerGroups) {
  for (const item of [category, ...category.prayers]) {
    assert.ok(en[item.titleGreek], 'Missing prayer menu entry for ' + item.id);
  }
  if (category.subtitle) assert.ok(en[category.subtitle], 'Missing prayer subtitle for ' + category.id);
}
const offices = Object.values(JSON.parse(read('Klimax/LiturgicalData/feast-offices.json')).offices);
for (const office of offices.filter(item => item.libraryTitle)) {
  assert.ok(en[office.libraryTitle], 'Missing feast office ' + office.libraryTitle);
}
const group = id => prayerGroups.find(item => item.id === id);
assert.equal(en[group('akolouthiai').titleGreek], 'Compline');
assert.equal(en[group('orologion').titleGreek], 'Horologion');
assert.equal(en[group('enarxi').titleGreek], 'Morning Prayers');
assert.equal(en[group('enarxi').titleGreek], en['Πρωινή προσευχή']);
assert.equal(en['Μικρὸν Ἀπόδειπνον'], en['Μικρό Απόδειπνο']);
assert.equal(en['Ἑσπερινός'], en['Εσπερινός']);
assert.equal(en['Ὄρθρος'], en['Όρθρος']);
assert.equal(en['Μεγάλες Ώρες'], 'Royal Hours');
assert.equal(en['Εσπερινός της Αγάπης'], 'Agape Vespers');
assert.equal(en['Εσπερινός της Γονυκλισίας'], 'Kneeling Vespers');
assert.equal(en['Εορτολόγιο'], 'Saints and Feasts');
assert.equal(en['Θεία Λειτουργία Ιωάννου τοῦ Χρυσοστόμου'], 'Divine Liturgy of St. John Chrysostom');
assert.equal(en['Χαμηλόφωνα'], 'In a low voice');
assert.equal(en['Πράξεις τῶν Ἀποστόλων'], 'Acts of the Apostles');
for (const size of ['Small', 'Great']) {
  assert.ok(group('parakliseis').prayers.some(item => en[item.titleGreek].startsWith(size + ' Paraklesis')));
}
const usage = load('en', 'InfoPlist');
assert.deepEqual(Object.keys(usage).sort(), Object.keys(load('el', 'InfoPlist')).sort());
assert.ok(usage.NSCameraUsageDescription && usage.NSPhotoLibraryAddUsageDescription);

const bundle = process.argv[2];
if (bundle) {
  let bytes = 0;
  const widget = join(bundle, 'PlugIns', 'WidgetsExtension.appex');
  const plist = path => JSON.parse(execFileSync('plutil', ['-convert', 'json', '-o', '-', path], { encoding: 'utf8' }));
  for (const root of [bundle, widget]) {
    assert.equal(plist(join(root, 'Info.plist')).CFBundleDevelopmentRegion, 'el');
    for (const excluded of ['en.lproj', 'services.en.json', 'Support-en.md', 'PrivacyPolicy-en.md']) {
      assert.ok(!existsSync(join(root, excluded)), 'Unexpected English resource in ' + root + '/' + excluded);
    }
  }
  for (const [root, table] of [[bundle, 'Localizable'], [widget, 'Localizable'], [bundle, 'InfoPlist']]) {
    const path = pathFor(root, 'el', table);
    assert.deepEqual(plist(path), load('el', table), 'Stale or incomplete ' + path);
    bytes += readFileSync(path).length;
  }
  for (const source of ['prayers.json', 'saints.json', 'scripture.json', 'LiturgicalData/sunday-gospels.json']) {
    const original = JSON.parse(read(join('Klimax', source)), (key, value) =>
      ['titleEnglish', 'nameEnglish', 'title_en'].includes(key) ? undefined : value);
    assert.deepEqual(JSON.parse(read(join(bundle, basename(source)))), original, 'Unexpected changes to ' + source);
  }
  console.log('Verified Greek-only catalogues and ' + bytes + ' bytes of Greek interface strings in the app and widget.');
}
console.log('Verified ' + Object.keys(el).length + ' Greek interface keys and the preserved English source table.');
