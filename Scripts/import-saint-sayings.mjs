// Rebuild the imported editions. Other catalogues and saved saying IDs stay intact.
import {readFileSync, writeFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const path = 'Klimax/saint-sayings.json';
const read = file => JSON.parse(readFileSync(file, 'utf8'));
const catalog = read(path);
const source = read('data/paisios-haidari-sayings.json');
const iakovos = read('data/iakovos-sayings.json');
const evmenios = read('data/evmenios-sayings.json');
const advice = read('data/saint-sayings-advice.json');
const portraits = read('data/saint-sayings-portraits.json');
assert.equal(source.sayings.length, 105);
assert.deepEqual(source.retiredBlocks, [19, 27, 44, 45, 47, 58, 87, 88, 89, 93, 106]);
assert(source.sayings.every(s => !source.retiredBlocks.includes(Number(s.id.split('-').at(-1)))));
assert(source.sayings.every(s => s.saintID === 'paisios' && s.id.startsWith('paisios-haidari-')));
assert(source.sayings.every(s => catalog.categories.some(c => c.id === s.categoryID)));

const upsert = (existing, additions) => [...new Map([...existing, ...additions].map(x => [x.id, x])).values()];
const saints = advice.saints.map(saint => {
  const photoIDs = portraits.filter(p => p.saintID === saint.id).map(p => p.id);
  assert(photoIDs.length, 'Missing portrait for ' + saint.name);
  return {...saint, photoID: photoIDs[0], photoIDs};
});
catalog.saints = upsert(catalog.saints, saints);
catalog.categories = upsert(catalog.categories, advice.categories);
// Replace each managed portrait pool in full so retired photos stay out of rotation.
catalog.photos = [
  ...source.photos,
  ...catalog.photos.filter(p => !/^(paisios|iakovos|evmenios|advice)-/.test(p.id)),
  ...iakovos.photos, ...evmenios.photos,
  ...portraits.map(({saintID, source, credit, ...photo}) => photo)
];
const priorPhotos = new Map(catalog.sayings.map(s => [s.id, s.photoID]));
catalog.sayings = [
  ...catalog.sayings.filter(s => !/^(paisios-haidari|iakovos-tsalikis|evmenios-saridakis|advice)-/.test(s.id)),
  ...iakovos.sayings, ...evmenios.sayings, ...source.sayings
];

// Prefer unused portraits within the topic, then the least-used across that saint.
// Older entries already have curated photos, so keep those assignments untouched.
function nextPhoto(saintID, categoryID, previous) {
  const earlier = catalog.sayings.filter(s => s.saintID === saintID);
  const pool = catalog.saints.find(s => s.id === saintID).photoIDs ?? [...new Set(earlier.map(s => s.photoID))];
  // Retiring one saying should not reshuffle the others or restore retired art.
  if (pool.includes(previous)) return previous;
  const uses = id => earlier.filter(s => s.photoID === id);
  const inTopic = id => uses(id).filter(s => s.categoryID === categoryID).length;
  return [...pool].sort((a,b) => inTopic(a) - inTopic(b) || uses(a).length - uses(b).length)[0];
}

const wordingLabels = {
  excerpt: 'Αυτούσιο παράθεμα κατά τη συλλογή',
  paraphrase: 'Νεοελληνική απόδοση του νοήματος',
  introducedExcerpt: 'Παράθεμα με εισαγωγή'
};
for (const {id, saintID, categoryID, text, source, url, wording, introduction} of advice.sayings) {
  assert(id.startsWith('advice-' + saintID + '-') && wordingLabels[wording], id);
  assert(catalog.categories.some(c => c.id === categoryID), id);
  assert(!/^«[^»]+»$/u.test(text), id);
  const photoID = nextPhoto(saintID, categoryID, priorPhotos.get(id));
  assert(catalog.photos.some(p => p.id === photoID), id);
  catalog.sayings.push({
    id, saintID, categoryID, text, source,
    sourceStatus: wordingLabels[wording],
    sourceChecked: false, featured: false, photoID,
    sourceNote: [advice.title, url, introduction && ('Εισαγωγή της σύνταξης «' + introduction + '»')].filter(Boolean).join(' · ')
  });
}
catalog.sourceVersion = advice.sourceVersion;
for (const rows of [catalog.sayings, catalog.photos, catalog.saints, catalog.categories]) {
  assert.equal(new Set(rows.map(s => s.id)).size, rows.length);
}
writeFileSync(path, JSON.stringify(catalog, null, 2) + '\n');
console.log(`Imported ${advice.sayings.length} sayings. Total ${catalog.sayings.length} across ${catalog.saints.length} saints.`);
