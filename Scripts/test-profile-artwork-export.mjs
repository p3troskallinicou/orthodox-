// Exercise the production export actor with a deterministic image encoder.
import {readFileSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';
const src=readFileSync('Klimax/VirtualIconostasis.swift','utf8');
const actor=src.slice(src.indexOf('private struct IconostasisArtworkRequest:'),src.indexOf('private struct VirtualIconostasisLayout:'));
const dir=mkdtempSync(join(tmpdir(),'profile-export-'));
const harness=`import Foundation
import CryptoKit
struct IconostasisWidgetSaint: Equatable { let id: String; let name: String; let imageFileName: String? }
enum WidgetSharedStore { static let containerURL: URL? = URL(fileURLWithPath: CommandLine.arguments[1]) }
final class UIImage {
 static var encodes = 0
 let asset: String
 init?(named: String) { if named == "missing" { return nil }; asset = named }
 func pngData() -> Data? {
  precondition(!Thread.isMainThread, "PNG conversion blocked the main thread")
  Self.encodes += 1
  return Data(asset.utf8)
 }
}
${actor}
@main struct Test {
 static func main() async throws {
  let worker = IconostasisArtworkExporter.shared
  let request = IconostasisArtworkRequest(id: "saint", name: "Saint", asset: "first")
  let first = await worker.prepare([request])
  let second = await worker.prepare([request])
  precondition(first == second && UIImage.encodes == 1, "Return visit re-encoded artwork")
  let changed = await worker.prepare([.init(id: "saint", name: "Saint", asset: "second")])
  precondition(changed[0].imageFileName != first[0].imageFileName, "Changed asset overwrote cached variant")
  let root = WidgetSharedStore.containerURL!
  try FileManager.default.removeItem(at: root.appendingPathComponent(first[0].imageFileName!))
  _ = await worker.prepare([request])
  precondition(UIImage.encodes == 3, "Missing cached file was not regenerated")
  let missing = await worker.prepare([.init(id: "missing", name: "Missing", asset: "missing")])
  precondition(missing[0].imageFileName == nil, "Missing asset emitted a broken filename")
  let ordered = await worker.prepare([.init(id: "second", name: "B", asset: "first"), request])
  precondition(ordered.map(\\.id) == ["second", "saint"], "Selection order changed")
  print("PASS: off-main export, cache reuse, asset changes, missing-file recovery and selection order")
 }
}
`;
try {
 const file=join(dir,'main.swift');writeFileSync(file,harness);
 let r=spawnSync('swiftc',['-parse-as-library','-module-cache-path',join(dir,'cache'),file,'-o',join(dir,'test')],{encoding:'utf8'});
 if(r.status===0)r=spawnSync(join(dir,'test'),[dir],{encoding:'utf8'});
 process.stdout.write(r.stdout||'');process.stderr.write(r.stderr||'');process.exitCode=r.status||0;
} finally {rmSync(dir,{recursive:true,force:true});}
