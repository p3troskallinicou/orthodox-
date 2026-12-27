import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
import {existsSync, readFileSync, statSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
const catalog = JSON.parse(readFileSync('Klimax/saint-sayings.json'));
const advice = JSON.parse(readFileSync('data/saint-sayings-advice.json'));
const portraits = JSON.parse(readFileSync('data/saint-sayings-portraits.json'));
const biographyIDs = JSON.parse(readFileSync('Klimax/saints.json')).ranks.flatMap(r => r.saints.map(s => s.id));
const existing = catalog.sayings.filter(s => !s.id.startsWith('advice-'));
const added = catalog.sayings.filter(s => s.id.startsWith('advice-'));
assert.equal(existing.length,174);
assert.equal(added.length,236);
assert.equal(catalog.saints.length,28);
assert.equal(catalog.categories.length,13);
assert.equal(catalog.photos.length,24 + portraits.length);
assert.equal(new Set(added.map(s=>s.saintID)).size,27);
assert.equal(new Set(added.map(s=>s.categoryID)).size,13);
assert.equal(new Set(catalog.sayings.map(s=>s.text)).size,410);
assert.equal(catalog.categories.find(c=>c.id==='friendship').title,'Φιλία και σχέσεις');
assert.equal(added.filter(s=>s.categoryID==='friendship').length,6);
assert.equal(new Set(catalog.saints.map(s=>s.shortName)).size,catalog.saints.length);
assert.equal(createHash('sha256').update(JSON.stringify(advice.sayings)).digest('hex'),
 'aa5f2bd9572c06fafe19f67154dba21d8f86eb656fc7e41e93949f065cb4ffdc');
const content = ({id,saintID,categoryID,text,source})=>({id,saintID,categoryID,text,source});
assert.deepEqual(added.map(content),advice.sayings.map(content));
assert.equal(added.filter(s=>s.sourceStatus==='Νεοελληνική απόδοση του νοήματος').length,211);
assert.equal(added.filter(s=>s.sourceStatus==='Αυτούσιο παράθεμα κατά τη συλλογή').length,24);
assert.equal(added.filter(s=>s.text.includes('«')).length,1);
const forgiveness=added.find(s=>s.id==='advice-nektarios-0005');
assert.equal(forgiveness.categoryID, 'forgiveness');
assert.equal(forgiveness.text,'Να σκέφτεσαι: «Τον συγχωρώ από την καρδιά μου. Δεν θα πω τίποτα εναντίον του. Δεν θα του ανταποδώσω το κακό.»');
assert.equal(forgiveness.sourceStatus,'Παράθεμα με εισαγωγή');
for (const {id,text} of catalog.sayings) assert.doesNotMatch(text,/^«[^»]+»$|^<<.*>>$|Πηγή$/u,id);
for(const {id} of advice.saints) {
 const pool = portraits.filter(p=>p.saintID===id);
 assert(pool.length>0 && pool.every(p=>p.source && p.credit),id);
 assert.deepEqual(catalog.saints.find(a=>a.id===id).photoIDs,pool.map(p=>p.id));
 const entries = added.filter(s=>s.saintID===id);
 assert.equal(new Set(entries.map(s=>s.photoID)).size,Math.min(entries.length,pool.length),id);
}
for (const key of ['sayings','saints','categories','photos']) assert.equal(new Set(catalog[key].map(x=>x.id)).size,catalog[key].length);
assert(catalog.sayings.every(s=>s.text && s.source && typeof s.sourceChecked==='boolean'));
assert(catalog.categories.every(c=>catalog.sayings.some(s=>s.categoryID===c.id)));
for (const s of catalog.sayings) {
 assert(catalog.saints.some(x=>x.id===s.saintID));
 assert(catalog.categories.some(x=>x.id===s.categoryID));
 assert(catalog.photos.some(x=>x.id===s.photoID));
}
for (const saint of catalog.saints) assert(catalog.photos.some(p=>p.id===saint.photoID));
const porfyriosSource=JSON.parse(readFileSync('data/porfyrios-sayings.json'));
const porfyrios=existing.filter(s=>s.saintID==='porfyrios');
assert.deepEqual(porfyrios.map(({id,categoryID,text})=>({id,categoryID,text})),porfyriosSource.sayings);
assert.deepEqual(catalog.categories.filter(c=>c.id.startsWith('porfyrios-')),porfyriosSource.categories);
assert(porfyrios.every(s=>!s.sourceChecked&&!s.featured&&s.sourceStatus===porfyriosSource.sourceStatus));
for (const [file,saintID,count] of [['iakovos-sayings','iakovos-tsalikis',5],['evmenios-sayings','evmenios-saridakis',32],['paisios-haidari-sayings','paisios',105]]) {
 const source=JSON.parse(readFileSync(`data/${file}.json`));
 const actual=existing.filter(s=>s.saintID===saintID);
 assert.equal(actual.length,count);assert.deepEqual(actual,source.sayings);
 for (const photo of source.photos) assert.deepEqual(catalog.photos.find(p=>p.id===photo.id),photo);
 if(source.saint) assert.deepEqual(catalog.saints.find(s=>s.id===saintID),source.saint);
}
const paisiosSource=JSON.parse(readFileSync('data/paisios-haidari-sayings.json'));
// Keep the transcription intact. Display text uses reviewed modern spelling
// and, for interviews, only a self-contained answer from the saint.
assert.equal(createHash('sha256').update(JSON.stringify(paisiosSource.sourceBlocks)).digest('hex'),
 '5b4d283c02135707119cd578b51d38abf83bcab7624b5e451c86ae3d906ab6f2');
assert.deepEqual(paisiosSource.retiredBlocks,[19,27,44,45,47,58,87,88,89,93,106]);
const coverage=[...paisiosSource.retiredBlocks];
for (const quote of paisiosSource.sayings) {
 const block=Number(quote.id.split('-').at(-1));
 const group=paisiosSource.groups[block]??[block];
 coverage.push(...group);
 assert(!paisiosSource.retiredBlocks.includes(block));
}
assert.deepEqual(coverage.sort((a,b)=>a-b),Array.from({length:129},(_,i)=>i+1));
for (const {id,text} of catalog.sayings) {
 assert.equal(text,text.trim().normalize('NFC'),id);
 assert.equal(text.split('«').length,text.split('»').length,id);
 assert.doesNotMatch(text,/[*“”]|(?:είπε|έλεγε) ο (?:Γέρων|Γέροντας|Άγιος)|Γέροντα,|Πα[ΐϊίι]σι(?:ος|ου)|ευκαιρείες|μακλακώση|ρποχωρούν|φαίνεατι|προσεύχεσθε|θα γίνη|να έχη/iu,id);
}
const sayingsByID=new Map(catalog.sayings.map(s=>[s.id,s.text]));
const retiredIDs = [
 ...paisiosSource.retiredBlocks.map(n => 'paisios-haidari-' + String(n).padStart(4,'0')),
 'iakovos-tsalikis-0001', 'porfyrios-0025', 'evmenios-saridakis-0002'
];
for (const id of retiredIDs) assert(!sayingsByID.has(id), id);
assert.match(sayingsByID.get('paisios-haidari-0095'), /το χωριό του, τον νομό του, το κράτος του/);
assert.match(sayingsByID.get('paisios-haidari-0101'), /Μαζεύει οργή Θεού\.$/);
assert.match(sayingsByID.get('paisios-haidari-0122'), /για να έχει κάποια αυταπάρνηση\.$/);
assert.match(sayingsByID.get('porfyrios-0016'), /θα σου συγχωρήσει τις αμαρτίες σου\.$/);
assert.match(sayingsByID.get('porfyrios-0033'), /στις ψυχές μας, αλλά σέβεται την ελευθερία μας\./);
assert.match(sayingsByID.get('porfyrios-0012'),/αισθητό χάδι/);
assert.match(sayingsByID.get('paisios-haidari-0016'),/ευκαιρίες/);
assert.match(sayingsByID.get('paisios-haidari-0126'),/^Ο διάβολος .*θα μαλακώσει .*θα γίνει .*θα ξεσπάσει/u);
assert(!catalog.sayings.some(s => s.id === 'iakovos-tsalikis-0001' || s.text.includes('Θα τα νουθετήσετε')));
assert(!catalog.sayings.some(s => s.text.includes('Να μην κάνει δουλειά')));
assert(catalog.photos.some(p => p.id === 'paisios-06' && p.asset === 'SaintSayingPaisios06'));
assert.match(sayingsByID.get('iakovos-tsalikis-0003'),/«ως κόκκον σινάπεως»/);
assert(catalog.sayings.every(s=>!s.id.startsWith('PAI-')),'Retire old IDs instead of assigning different text to saved favourites');
assert.equal(new Set(catalog.sayings.filter(s=>s.saintID==='paisios').map(s=>s.photoID)).size,7);
assert.equal(new Set(catalog.sayings.filter(s=>s.saintID==='evmenios-saridakis').map(s=>s.photoID)).size,6);
assert.equal(catalog.sayings.find(s=>s.id==='evmenios-saridakis-0027').photoID,'evmenios-08');
assert(!existsSync('Klimax/Assets.xcassets/SaintSayingEvmenios09.imageset'), 'Do not bundle the pixelated thumbnail');
for (const name of ['Petros02', 'Pavlos03', 'Vasileios02', 'Chrysostomos04',
                    'IoannisKlimakos02', 'IoannisTheologos03', 'Antonios02', 'KosmasAitolos02']) {
 const asset = 'SaintSaying' + name;
 assert(!catalog.photos.some(p => p.asset === asset), 'Retired portrait returned to rotation: ' + asset);
 assert(!existsSync(`Klimax/Assets.xcassets/${asset}.imageset`), 'Retired portrait still bundled: ' + asset);
}
for (const saintID of ['porfyrios','evmenios-saridakis','iakovos-tsalikis']) {
 const poolSize=new Set(existing.filter(s=>s.saintID===saintID).map(s=>s.photoID)).size;
 for (const category of catalog.categories) {
  const group=existing.filter(s=>s.saintID===saintID&&s.categoryID===category.id);
  assert.equal(new Set(group.map(s=>s.photoID)).size, Math.min(group.length,poolSize), 'Use every available portrait before repeating within a topic');
  for (const s of group) assert(group.filter(t=>t.photoID===s.photoID).length <= Math.ceil(group.length/poolSize),s.id);
 }
}
let imageBytes=0, newBytes=0;
const uniqueImages=new Set();
for (const photo of catalog.photos) {
 const path=`Klimax/Assets.xcassets/${photo.asset}.imageset/`;
 const manifest=JSON.parse(readFileSync(path+'Contents.json'));
 const bytes=readFileSync(path+manifest.images.find(i=>i.filename).filename);
 const hash=createHash('sha256').update(bytes).digest('hex');
 assert(!uniqueImages.has(hash), photo.asset);
 uniqueImages.add(hash);
 if(!photo.id.startsWith('advice-')) imageBytes+=bytes.length;
 else if(photo.asset.startsWith('SaintSaying')) newBytes+=bytes.length;
 assert(bytes[0]===0xff&&bytes[1]===0xd8||bytes.subarray(1,4).toString()==='PNG');
 assert(photo.width>=250&&photo.height>=440, 'Check full-screen portrait resolution for '+photo.id);
 assert(photo.subjectTop>=0&&photo.subjectTop<=.8);
 for(const field of ['cardFocusX','reelFocusX','textStart']) if(photo[field]!==undefined)assert(photo[field]>=0&&photo[field]<=1);
}
assert(imageBytes<12_000_000,'Keep the original collections below 12 MB');
assert(newBytes<12_000_000,'Keep additional image assets below 12 MB, excluding shared icons');
const model=readFileSync('Klimax/SaintSayings.swift','utf8');
const swiftTests=`
let catalog = try JSONDecoder().decode(SaintSayingsCatalog.self, from: Data(contentsOf: URL(fileURLWithPath: "Klimax/saint-sayings.json")))
assert(catalog.isValid && catalog.sayings.count == 410)
let directory = catalog.saints(matching: "  ")
assert(directory.count == 28 && directory.prefix(2).map(\\.id) == ["amfilochios-makris", "antonios"])
assert(Set(directory.map(\\.favoriteID)).count == directory.count)
let biographyIDs = Set<String>(${JSON.stringify(biographyIDs)})
assert(directory.filter { !biographyIDs.contains($0.favoriteID) }.map(\\.id) == ["isaak-syros"])
assert(directory.first { $0.id == "pavlos" }?.favoriteID == "paulos")
assert(directory.first { $0.id == "iakovos-tsalikis" }?.favoriteID == "iakovostheoforos")
assert(catalog.saints(matching: "  ΣΑΡΙΔΑΚΗσ  Ευμενιος ").map(\\.id) == ["evmenios-saridakis"])
assert(catalog.saints(matching: "ΠΑΙΣΙΟΣ").map(\\.id) == ["paisios"])
assert(catalog.saints(matching: "ιωαννης").count == 4)
assert(catalog.saints(matching: "Εφραίμ").count == 2)
assert(catalog.saints(matching: "Κρονστ").map(\\.id) == ["ioannis-kronstadt"])
assert(catalog.saints(matching: "zzzzz").isEmpty)
var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "Europe/Nicosia")!
let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 30))!
assert(catalog.dailySayings(on: start, limit: 0).isEmpty)
var rotation = Set<String>()
for offset in 0..<catalog.saints.count {
 let day = calendar.date(byAdding: .day, value: offset, to: start)!
 let trio = catalog.dailySayings(on: day, limit: 3, calendar: calendar)
 assert(trio.count == 3 && Set(trio.map(\\.saintID)).count == 3)
 assert(trio[0].text.count <= 105)
 let evening = calendar.date(byAdding: .hour, value: 21, to: day)!
 assert(catalog.dailySayings(on: evening, limit: 1, calendar: calendar) == [trio[0]])
 rotation.insert(trio[0].saintID)
}
assert(rotation == Set(catalog.saints.map(\\.id)))
assert(catalog.categories(for: "paisios").count == 12)
assert(catalog.categories(for: "evmenios-saridakis").count == 10)
assert(catalog.categories(for: "porfyrios").count == 10)
assert(catalog.categories(for: "iakovos-tsalikis").count == 6)
assert(catalog.collection(saintID: "nektarios", categoryID: "forgiveness", query: "συγχωρω απο").map(\\.id) == ["advice-nektarios-0005"])
assert(catalog.collection(favoriteIDs: ["advice-nektarios-0005","porfyrios-0001"]).count == 2)
let saved: Set<String> = ["PAI-001", "paisios-haidari-0001", "evmenios-saridakis-0001", "porfyrios-0001"]
assert(SaintSayingFavorites.decode(SaintSayingFavorites.encode(saved)) == saved)
assert(catalog.collection(favoriteIDs: saved).count == 3)
assert(catalog.collection(favoriteIDs: ${JSON.stringify(["PAI-001",...retiredIDs])}).isEmpty)
assert(SaintSayingFavorites.decode(Data("invalid".utf8)).isEmpty)
let order = Array(catalog.sayings.map(\\.id).reversed())
assert(catalog.collection(order: order).map(\\.id) == order)
let filtered = catalog.collection(categoryID: "porfyrios-prayer-trust", order: order)
assert(filtered.count == 57)
assert(filtered.map(\\.id) == order.filter { id in filtered.contains { $0.id == id } })
assert(catalog.filtered(saintID: "paisios", categoryID: nil, query: "ΟΞΥΓΟΝΟ").count == 1)
assert(catalog.filtered(saintID: "evmenios-saridakis", categoryID: nil, query: "ΣΤΕΝΟΧΩΡΕΙ").count == 1)
for saint in catalog.saints {
 let feed = catalog.collection(saintID: saint.id, order: order)
 assert(!feed.isEmpty && feed.allSatisfy { $0.saintID == saint.id })
 assert(feed.map(\\.id) == order.filter { id in feed.contains { $0.id == id } })
 if let portraits = saint.photoIDs {
  var seen = Set<String>()
  for offset in 0..<portraits.count {
   let day = calendar.date(byAdding: .day, value: offset, to: start)!
   let night = calendar.date(byAdding: .hour, value: 23, to: day)!
   let id = catalog.photo(for: feed[0], on: day, calendar: calendar).id
   assert(catalog.photo(for: feed[0], on: night, calendar: calendar).id == id)
   seen.insert(id)
  }
  assert(seen == Set(portraits))
 }
}
assert(catalog.collection(favoriteIDs: saved, order: order).map(\\.id) == order.filter { saved.contains($0) })
let search = catalog.collection(query: "ΠΡΟΣΕΥΧΗ", order: order)
assert(search.count >= 2 && search.map(\\.id) == order.filter { id in search.contains { $0.id == id } })
assert(catalog.collection(order: order).map(\\.id) == order)
for natural in [20.0, 180.0, 500.0, 1500.0] {
 for available in [100.0, 350.0, 650.0] {
  let layout = SaintSayingTextLayout(naturalHeight: natural, availableHeight: available, lineHeight: 34)
  assert(layout.needsExpansion == (natural > available))
  assert(layout.height(expanded: false) <= layout.height(expanded: true))
  assert(layout.height(expanded: true) <= available)
  if natural <= available { assert(layout.height(expanded: false) == natural) }
  else { assert(layout.height(expanded: false) <= 204) }
 }
}
for photo in catalog.photos {
 if photo.id.hasPrefix("advice-") {
  let faceY = photo.faceY!
  for size in [CGSize(width: 175, height: 272), CGSize(width: 196, height: 292), CGSize(width: 300, height: 350)] {
   let tile = photo.galleryRect(in: size, layout: .tile)
   let center = (tile.minY + tile.height * faceY) / size.height
   assert((0.08...0.45).contains(center), photo.id)
  }
 }
 for layout: SayingPhoto.GalleryLayout in [.tile, .feature, .avatar] {
  for size in [CGSize(width:46,height:46), CGSize(width:150,height:255), CGSize(width:220,height:246), CGSize(width:408,height:265)] {
   let crop = photo.galleryRect(in: size, layout: layout)
   assert(abs(crop.width / crop.height - photo.width / photo.height) < 0.001)
   assert(crop.minX <= 0 && crop.maxX >= size.width - 0.001)
   assert(crop.minY <= 0 && crop.maxY >= size.height - 0.001)
  }
 }
 for size in [CGSize(width:175,height:330),CGSize(width:386,height:685),CGSize(width:393,height:852),CGSize(width:430,height:932)] {
  let image = photo.cardImageRect(in: size)
  assert(abs(image.width / image.height - photo.width / photo.height) < 0.001)
  assert(image.minX <= 0 && image.maxX >= size.width - 0.001 && image.height >= size.height - 0.001)
  let text = photo.cardTextRegion(in: size)
  assert(text.minY >= 0 && text.maxY <= size.height + 0.001)
  let immersive = photo.immersiveImageRect(in: size)
  assert(abs(immersive.width / immersive.height - photo.width / photo.height) < 0.001)
  assert(immersive.minX <= 0 && immersive.maxX >= size.width - 0.001 && immersive.height >= size.height - 0.001)
  assert(immersive.minY == 0)
  let subject = immersive.minX + immersive.width * photo.subjectX
  assert(subject >= 0 && subject <= size.width)
 }
}
// Portrait crop metadata must never shift the reading area between pages.
for height: CGFloat in [330, 685, 852, 874, 932] {
 for inset: CGFloat in [0, 34] {
  let reader = SaintSayingReaderLayout(height: height, bottomInset: inset)
  if height >= 685 { assert(reader.top == height * 0.60) }
  assert(reader.top >= 86 && reader.top <= height * 0.60)
  assert(reader.readingHeight >= 120)
  assert(reader.top + reader.readingHeight <= height - inset - 84 + 0.001)
 }
}
print("PASS: native catalog, retired favourite IDs, filtering, shuffled order, bounded expandable text, reader alignment and photo geometry")
`;
if (!process.argv.includes('--data-only')) {
 const result=spawnSync('swift',['-module-cache-path','/tmp/klimax-sayings-test-cache','-'],{input:model+swiftTests,encoding:'utf8'});
 process.stdout.write(result.stdout??'');process.stderr.write(result.stderr??'');assert.equal(result.status,0);
} else console.log('SKIP: Swift runtime assertions (--data-only); native compilation is verified by the simulator workflow.');
const ui=readFileSync('Klimax/SaintSayingsView.swift','utf8');
assert.doesNotMatch(ui, /showSource|sourceDetails|sayings\.reader\.source|saying\.source\b|current\.sourceChecked/,
  'Readers, shared sayings and the feed keep source metadata off screen');
const gallery=ui.slice(ui.indexOf('private struct SaintSayingsGallery:'), ui.indexOf('private struct SayingPortrait:'));
assert(gallery.includes('_orderedIDs = State(initialValue: catalog.sayings.map(\\.id).shuffled())'),
 'Shuffle once per gallery visit, never on a scroll or a filter change');
assert(gallery.includes('order: orderedIDs') && gallery.includes('orderedIDs: $orderedIDs'),
 'Use the same visit order in the gallery and feed');
assert(!ui.includes('if next == .mixed { showsFeed = true }'), 'Collection changes must not present another screen');
assert(ui.includes('sayings.openFeed') && ui.includes('sayings.feed.saint'));
assert(gallery.includes('sayings.openDirectory') && ui.match(/SayingSaintDirectory\(catalog:/g)?.length === 2);
assert(gallery.includes('ForEach(alphabeticalSaints)') && gallery.includes('SayingStripIndicator('));
assert(ui.includes('stars.toggle(id: author.favoriteID)') && ui.includes('Αγαπημένοι Άγιοι'));
assert(!ui.includes('.preferredColorScheme(.dark)'), 'Feed appearance must not darken the presenting gallery');
assert(gallery.includes('sayings.gallery') && gallery.includes('Κάθετη ροή'));
assert(gallery.includes('firstID: sayings.first?.id'), 'Open the vertical feed on the same saying as the gallery');
assert(!ui.includes('portraitReaderPage'), 'All readers use the same photographic background');
assert(ui.includes('SayingArtwork(photo: photo)'));
console.log(`PASS: 410 sayings, 13 categories, 28 saints, ${catalog.photos.length} portraits (${Math.round(newBytes/1024)} KB added), 129 original Paisios blocks preserved, retired entries excluded.`);
