// Preserve explicit directions from the Greek column independently of the
// shared string pool. A doxology can be spoken in several different contexts.
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { parseGreekColumn } from "./greek-office.mjs";
import { proofreadLine } from "./proofread-greek.mjs";

const key = line => line.normalize("NFC").replaceAll("ʼ", "’");

export function annotateOfficeVoices(directory, feastBook, dailyBook) {
  const sources = new Map();
  const pairs = new Map();
  for (const file of readdirSync(directory).sort()) {
    const spec = /^(\d{8})-(\w+)\.html$/.exec(file);
    if (!spec) continue;
    const cues = new Map();
    const lines = parseGreekColumn(readFileSync(join(directory, file), "utf8"), cues)
      .map(line => key(proofreadLine(line)));
    sources.set(file, { lines, cues });
    // When an older day's original is unavailable, only reuse an identical
    // consecutive prayer AND conclusion in the same type of office.
    for (const [i, voice] of cues) {
      if (voice === "silent" && cues.get(i+1) === "aloud") {
        pairs.set(spec[2] + "|" + lines[i], lines[i+1]);
      }
    }
  }

  function annotate(office, pool, files) {
    const lines = office.body.map(i => key(pool[i]));
    const voices = {};
    for (const file of files) {
      const source = sources.get(file);
      if (!source) continue;
      // Match the final edited paragraphs, since headings, readings and
      // optional memorials can change positions relative to the original.
      for (const [i, voice] of source.cues) {
        const line = source.lines[i];
        const j = lines.indexOf(line);
        if (j < 0) continue;
        if (lines.lastIndexOf(line) === j) {
          voices[j] = voice;
        } else {
          for (let k = j; k < lines.length; k++) {
            if (lines[k] === line && lines[k-1] === source.lines[i-1]) voices[k] = voice;
          }
        }
      }
    }
    if (office.code && !files.some(f => sources.has(f))) {
      for (let i = 0; i + 1 < lines.length; i++) {
        if (pairs.get(office.code + "|" + lines[i]) === lines[i+1]) {
          voices[i] = "silent";
          voices[i+1] = "aloud";
        }
      }
    }
    // Edited services can omit an entire prayer, leaving its conclusion alone.
    let quiet = false;
    for (const [i, voice] of Object.entries(voices)) {
      if (voice === "aloud" && !quiet) delete voices[i];
      quiet = voice === "silent";
    }
    delete office.priestVoices;
    if (Object.keys(voices).length) office.priestVoices = voices;
  }

  for (const office of Object.values(feastBook.offices)) {
    const files = office.sources.flatMap(url => {
      const match = /\/s\/(\d{4})\/(\d{2})\/(\d{2})\/(\w+)\//.exec(url);
      return match ? [match[1]+match[2]+match[3]+"-"+match[4]+".html"] : [];
    });
    annotate(office, feastBook.strings, files);
  }
  for (const day of dailyBook.entries) {
    for (const office of [day.orthros, day.vespers]) {
      annotate(office, dailyBook.strings, [office.source_date.replaceAll("-", "")+"-"+office.code+".html"]);
    }
  }
}
