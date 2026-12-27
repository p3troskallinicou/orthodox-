// Run production decoding/cache and audio-index logic with controlled inputs.
import {readFileSync, writeFileSync, mkdtempSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';
const kit = readFileSync('Klimax/AthosDesignKit.swift', 'utf8');
const audio = readFileSync('Klimax/AthosAudioView.swift', 'utf8');
const cache = kit.slice(kit.indexOf('final class CardArtworkCache:'), kit.indexOf('struct PreparedCardArtwork'));
const index = audio.slice(audio.indexOf('struct AthosAudioCatalogueIndex'), audio.indexOf('struct AthosAudioView:'));
const dir = mkdtempSync(join(tmpdir(), 'transition-workloads-'));
const program = `import Foundation
final class UIImage: NSObject {
    static var decodes = 0
    let cgImage: (bytesPerRow: Int, height: Int)? = (4, 1)
    init?(named: String) { if named == "missing" { return nil }; super.init() }
    init?(contentsOfFile: String) { super.init() }
    func preparingForDisplay() -> UIImage? {
        precondition(!Thread.isMainThread, "Image preparation blocks the UI")
        Self.decodes += 1
        return self
    }
}
struct Homily { let id: String; let isVideo: Bool; let isAudioAvailable: Bool; let isShort: Bool?; let durationSeconds: Int? }
struct Subject { let id: String; let episodes: [Homily] }
struct AthosAudioSpeaker { let episodes: [Homily] }
enum AthosAudioSpeakerCatalog {
    static func profiles(from episodes: [Homily]) -> [AthosAudioSpeaker] {
        [.init(episodes: episodes), .init(episodes: [])]
    }
}
${cache}
${index}
@main struct Test {
 static func main() async {
    let worker = CardArtworkLoader.shared
    async let one = worker.image(named: "cover")
    async let two = worker.image(named: "cover")
    let pair = await (one, two)
    precondition(pair.0 === pair.1 && UIImage.decodes == 1, "Grid and destination decoded the same cover twice")
    let other = await worker.image(named: "poster")
    precondition(other !== pair.0 && UIImage.decodes == 2, "Different artwork reused stale pixels")
    let file = URL(fileURLWithPath: "/tmp/photo.jpg")
    _ = await worker.image(at: file)
    _ = await worker.image(at: file)
    precondition(UIImage.decodes == 3, "Notebook photo decoded repeatedly")
    CardArtworkCache.shared.images.removeAllObjects()
    _ = await worker.image(named: "cover")
    precondition(UIImage.decodes == 4, "Evicted artwork was not recovered")
    let missing = await worker.image(named: "missing")
    precondition(missing == nil)
    let source = [
        Subject(id: "mixed", episodes: [
            Homily(id: "z", isVideo: true, isAudioAvailable: true, isShort: nil, durationSeconds: 300),
            Homily(id: "b", isVideo: false, isAudioAvailable: true, isShort: nil, durationSeconds: 900),
            Homily(id: "a", isVideo: false, isAudioAvailable: false, isShort: true, durationSeconds: 100),
            Homily(id: "c", isVideo: false, isAudioAvailable: true, isShort: false, durationSeconds: 3600)
        ]), Subject(id: "empty", episodes: [])
    ]
    let result = AthosAudioCatalogueIndex(subjects: source)
    precondition(result.subjects.map(\\.id) == ["mixed"])
    precondition(result.episodes.map(\\.id) == ["b", "a", "c"])
    precondition(result.playable.map(\\.id) == ["b", "c"])
    precondition(result.shortEpisodes.map(\\.id) == ["b"])
    precondition(result.speakers.count == 2 && result.speakers.first?.episodes.count == 3)
    precondition(result.audioSpeakers.count == 1 && result.audioSpeakers.first?.episodes.count == 3)
    precondition(AthosAudioCatalogueIndex().speakers.isEmpty)
    print("PASS: off-main image preparation; concurrent cache reuse, eviction recovery, notebook reuse; audio filtering and order preserved")
 }
}
`;
try {
 const file=join(dir,'main.swift');writeFileSync(file, program);
 let result=spawnSync('swiftc',['-parse-as-library','-module-cache-path',join(dir,'cache'),file,'-o',join(dir,'test')],{encoding:'utf8'});
 if(result.status===0) result=spawnSync(join(dir,'test'),[],{encoding:'utf8'});
 process.stdout.write(result.stdout || '');process.stderr.write(result.stderr || '');
 process.exitCode=result.status ?? 1;
} finally {rmSync(dir,{recursive:true,force:true});}
