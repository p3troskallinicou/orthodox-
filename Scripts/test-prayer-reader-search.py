#!/usr/bin/env python3
"""Exercise production search with the full bundled long-service corpus."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = (root / "Klimax/PrayerSection.swift").read_text()
start = source.index("private struct PrayerSearchResult:")
end = source.index("// ===========================================================================", start)
production = source[start:end]
checks = r'''
@main struct ReaderSearchChecks {
    static func main() async throws {
        let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let categories = json["categories"] as! [[String: Any]]
        let prayers = categories.flatMap { $0["prayers"] as! [[String: Any]] }
        let bodies = prayers.map { $0["body"] as! [String] }
        let book = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
        let english = try JSONSerialization.jsonObject(with: book) as! [String: Any]
        let editions = english["prayers"] as! [String: [String: Any]]
        let extras = english["additionalPrayers"] as! [String: [String: Any]]
        let englishBodies = (Array(editions.values) + Array(extras.values)).map { $0["body"] as! [String] }
        let optina = extras["en-optina-elders"]!["body"] as! [String]
        precondition(PrayerReaderSearch.search(optina, query: "tranquility").first?.paragraphIndex == 0)
        let thanks = editions["orthodox-prayer-book-metalipseos-meta"]!["body"] as! [String]
        precondition(PrayerReaderSearch.search(thanks, query: "St. Basil").first?.paragraphIndex == 4)
        let akathist = editions["chairetismoi-theotokou"]!["body"] as! [String]
        let lastStanza = PrayerReaderSearch.search(akathist, query: "Stanza 24")
        precondition(lastStanza.count == 1 && akathist[lastStanza[0].paragraphIndex] == "@h:Stanza 24")
        let sixth = editions["orthodox-prayer-book-ora6"]!["body"] as! [String]
        let psalm = PrayerReaderSearch.search(sixth, query: "Psalm 90")
        precondition(psalm.count == 1 && sixth[psalm[0].paragraphIndex] == "@h:Psalm 90")
        let bedtime = extras["en-before-sleep"]!["body"] as! [String]
        precondition(PrayerReaderSearch.search(bedtime, query: "a watchful mind").count == 1)
        let first = editions["orthodox-prayer-book-psaltirion-1"]!["body"] as! [String]
        precondition(PrayerReaderSearch.search(first, query: "psalm 1").first?.paragraphIndex == 2)
        precondition(PrayerReaderSearch.search(first, query: "Blessed is the man").first?.paragraphIndex == 3)
        let longest = bodies.max { $0.count < $1.count }!
        precondition(longest.count == 651)
        let last = PrayerReaderSearch.search(longest, query: "Στερεωσαι")
        precondition(last.count == 1 && last[0].paragraphIndex == 641)
        let amens = PrayerReaderSearch.search(longest, query: "Αμην")
        precondition(amens.count == 68 && amens.last?.paragraphIndex == 650)
        precondition(Set(amens.map(\.id)).count == amens.count)
        let sample = ["@h:  Κύριε  ", "@s:Ἱερεύς|Κύριε, κύριε.",
                      "@link:target|Κύριε", "🙏 Κύριε", "@r: κύριε", "@m: ΚΥΡΙΕ"]
        let matches = PrayerReaderSearch.search(sample, query: " κυριε ")
        precondition(matches.count == 6 && !matches.contains { $0.paragraphIndex == 2 })
        precondition(matches.filter { $0.paragraphIndex == 1 }.map(\.ordinal) == [0, 1])
        for body in bodies + englishBodies + [sample] {
            for query in ["Αμην", "κυριε", "θεου", "ΔΟΞΑ", "lord", "Psalm", "ανυπαρκτηλεξηxyz", " "] {
                let found = PrayerReaderSearch.search(body, query: query)
                for result in found {
                    let text = PrayerReaderSearch.visibleText(in: body[result.paragraphIndex])!
                    let a = text.index(text.startIndex, offsetBy: result.startOffset)
                    let b = text.index(text.startIndex, offsetBy: result.endOffset)
                    precondition(String(text[a..<b]).compare(query.trimmingCharacters(in: .whitespaces),
                        options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame)
                }
                if query.trimmingCharacters(in: .whitespaces).isEmpty || query == "ανυπαρκτηλεξηxyz" {
                    precondition(found.isEmpty)
                }
            }
        }
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return PrayerReaderSearch.search(longest, query: "α")
        }
        let cancelledResults = await cancelled.value
        precondition(cancelledResults.isEmpty)
        print("PASS: \(bodies.count) Greek and \(englishBodies.count) English texts, offsets, markers and cancellation")
    }
}
'''
with tempfile.TemporaryDirectory(prefix="klimax-reader-search-") as folder:
    stage = Path(folder)
    swift = stage / "ReaderSearch.swift"
    swift.write_text("import Foundation\n" + production + checks)
    executable = stage / "reader-search"
    subprocess.run(["xcrun", "swiftc", "-parse-as-library", "-module-cache-path",
                    str(stage / "cache"), str(swift), "-o", str(executable)], check=True)
    subprocess.run([str(executable), str(root / "Klimax/prayers.json"),
                    str(root / "Klimax/services.en.json")], check=True)
