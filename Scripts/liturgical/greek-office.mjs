// Shared Greek-column reader for the daily corpus and feast supplements.
function decodeEntities(value) {
  const named = new Map([
    ["amp", "&"], ["lt", "<"], ["gt", ">"], ["quot", "\""],
    ["apos", "'"], ["nbsp", " "], ["hellip", "…"], ["middot", "·"],
    ["ndash", "–"], ["mdash", "—"], ["lsquo", "‘"], ["rsquo", "’"],
    ["ldquo", "“"], ["rdquo", "”"],
  ]);
  return value.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (match, entity) => {
    if (entity.startsWith("#x")) return String.fromCodePoint(Number.parseInt(entity.slice(2), 16));
    if (entity.startsWith("#")) return String.fromCodePoint(Number.parseInt(entity.slice(1), 10));
    return named.get(entity.toLowerCase()) ?? match;
  });
}

function visibleText(html) {
  return decodeEntities(html
    .replace(/<a\b[^>]*>[\s\S]*?<\/a>/gi, " ")
    .replace(/<br\s*\/?>/gi, "\n")
    .replace(/<[^>]+>/g, " "))
    .replace(/\s+/g, " ")
    .trim();
}

function searchKey(value) {
  return value.normalize("NFD").replace(/\p{M}/gu, "")
    .toLocaleLowerCase("el-GR").replaceAll("ς", "σ")
    .replace(/[^\p{L}\p{N}]+/gu, " ").trim();
}

function speakerFrom(label) {
  const key = searchKey(label);
  if (key.startsWith("ιερευσ")) return "Ἱερεύς";
  if (key.startsWith("αρχιερευσ") || key.startsWith("επισκοποσ")) return "Ἀρχιερεύς";
  if (key.startsWith("διακονοσ")) return "Διάκονος";
  if (key.startsWith("χοροσ") || key.startsWith("ψαλτησ")
      || key.includes("χοροσ") || key === "κληροσ" || key === "κληροσ και λαοσ") return "Χορός";
  if (key.startsWith("λαοσ")) return "Λαός";
  if (key.startsWith("αναγνωστησ")) return "Ἀναγνώστης";
  return null;
}

function withoutResponseParentheses(value) {
  const trimmed = value.trim();
  // Only strip a single enclosing response. A placeholder and a repetition
  // at opposite ends of the same line have independent parentheses.
  const wrapped = trimmed.match(/^\(\s*([^()]*)\s*\)$/u);
  if (wrapped && /^(?:δισ|τρισ|απαξ|εκ τριτου|(?:απαξ η )?(?:εκ )?(?:β|γ|δ|ιβ|μ) ?[ʹʼ]?|\d{1,2})$/u.test(searchKey(wrapped[1]))) {
    return trimmed;
  }
  return (wrapped?.[1] ?? trimmed).trim();
}

function normalizedHeading(text) {
  const prayerHeading = text.match(/^ΕΥΧΗ\s+(.+)$/u);
  if (prayerHeading) return normalizedHeading(`Εὐχὴ ${prayerHeading[1]}`);
  const letters = [...text].filter((character) => /\p{L}/u.test(character));
  if (letters.length >= 4 && letters.every((character) => character === character.toLocaleUpperCase("el-GR"))) {
    const lower = text.toLocaleLowerCase("el-GR");
    return lower.charAt(0).toLocaleUpperCase("el-GR") + lower.slice(1);
  }
  return text;
}

function parseGreekColumn(html, priestVoices = null) {
  const body = [];
  let currentSpeaker = null;
  let pendingVoice = null;
  let lastQuiet = null;
  const leftCells = [...html.matchAll(/<td\s+class=['"]leftCell['"][^>]*>([\s\S]*?)<\/td>/gi)];

  for (const cell of leftCells) {
    const paragraphs = [...cell[1].matchAll(/<p\s+class=['"]([^'"]+)['"][^>]*>([\s\S]*?)<\/p>/gi)];
    for (const paragraph of paragraphs) {
      const kind = paragraph[1].toLowerCase();
      const text = visibleText(paragraph[2]).replace("Liturgy - Variable Parts", "Μεταβλητά μέρη της Θείας Λειτουργίας").replace(/\bN(?=ʹ)/gu, "Ν");
      if (!text) continue;
      if (/[A-Za-z]{4}/u.test(text) && !/[\u0370-\u03ff\u1f00-\u1fff]/u.test(text)) continue;

      if (["servicesourcestitle", "servicesources", "servicesourcessection", "source", "source0"]
          .includes(kind) || /^(?:b|e)(?:r|m)c_/u.test(kind) || /^bkmrk/u.test(kind)) {
        continue;
      }

      // Some service pages expose actor changes as plain/rubric paragraphs.
      // Treat a standalone role label as state, never as visible prayer text.
      const standaloneRole = /^(?:ΑΡΧΙ)?ΙΕΡΕΥΣ|^ΔΙΑΚΟΝΟΣ|^ΑΝΑΓΝΩΣΤΗΣ|^(?:ΔΕΞΙΟΣ |ΑΡΙΣΤΕΡΟΣ )?ΧΟΡΟΣ|^ΚΛΗΡΟΣ(?: ΚΑΙ ΛΑΟΣ)?/u.test(text)
        ? speakerFrom(text)
        : null;
      if (standaloneRole && !text.includes(":")) {
        currentSpeaker = standaloneRole;
        pendingVoice = null;
        if (priestVoices && currentSpeaker === "Ἱερεύς") {
          const direction = searchKey(text);
          if (/ (χαμηλοφωνωσ|μυστικωσ)$/u.test(direction)) pendingVoice = "silent";
          else if (direction.endsWith(" εκφωνωσ")) pendingVoice = "aloud";
          else lastQuiet = null;
        }
        continue;
      }

      // A title may separate the actor from his prayer. Never attach a cue
      // to the heading itself, to a stage direction, or to the next actor.
      if (pendingVoice && !["designation", "mixed", "chapverse"].includes(kind)) {
        if (["inaudible", "dialog", "prayer", "prayerzero"].includes(kind)) {
          // Keep one cue for a continuous prayer, even when the deacon
          // responds. A separately titled prayer begins a new passage.
          const beginsPrayer = lastQuiet === null ||
            body.slice(lastQuiet + 1).some(line => /^@[hr]:Ε[ὐυ]χ/u.test(line));
          if (pendingVoice === "aloud" || beginsPrayer) priestVoices.set(body.length, pendingVoice);
          lastQuiet = pendingVoice === "silent" ? body.length : null;
        }
        pendingVoice = null;
      }

      if (kind === "dialogwithactor") {
        const match = text.match(/^([^:：]+)[:：]\s*(.*)$/u);
        const speaker = match ? speakerFrom(match[1]) : null;
        const dialogue = withoutResponseParentheses(match?.[2] ?? "");
        if (speaker && dialogue) body.push(`@s:${speaker}|${dialogue}`);
        else body.push(text);
        currentSpeaker = null;
        continue;
      }

      if (kind === "designation" || kind === "chapverse") {
        currentSpeaker = null;
        body.push(`@h:${normalizedHeading(text)}`);
        continue;
      }
      if (kind === "mode") {
        currentSpeaker = null;
        body.push(`@m:${text}`);
        continue;
      }
      if (["rubric", "mixed", "break"].includes(kind)) {
        currentSpeaker = null;
        if (/^_+$/u.test(text) || ["ορθροσ", "εσπερινοσ"].includes(searchKey(text))) continue;
        body.push(`@r:${normalizedHeading(text)}`);
        continue;
      }
      if (kind === "actor") {
        const match = text.match(/^([^:：]+)[:：]?\s*(.*)$/u);
        const speaker = match ? speakerFrom(match[1]) : null;
        currentSpeaker = speaker;
        const dialogue = withoutResponseParentheses(match?.[2] ?? "");
        if (speaker && dialogue) body.push(`@s:${speaker}|${dialogue}`);
        else if (!speaker) body.push(`@r:${text}`);
        continue;
      }
      if (kind === "inaudible") {
        body.push(currentSpeaker ? `@s:${currentSpeaker}|${text}` : `@r:${text}`);
        continue;
      }

      const isContent = [
        "dialog", "dialogzero", "prayer", "prayerzero", "reading", "readingzero",
        "hymn", "chant", "verse", "greekmelody",
      ].includes(kind);
      if (!isContent) {
        const heading = normalizedHeading(text);
        body.push(heading === text ? text : `@h:${heading}`);
      } else if (/^\(\s*(?:Ἀμ[ήή]ν|Κ[ύύ]ριε,?\s*ἐλ[έέ]ησον|Σο[ίί],?\s*Κ[ύύ]ριε)/u.test(text)
          || (currentSpeaker === "Ἱερεύς" && /^(?:Ἀμ[ήή]ν|Κ[ύύ]ριε,?\s*ἐλ[έέ]ησον)/u.test(text))) {
        body.push(`@s:Χορός|${withoutResponseParentheses(text)}`);
      } else if (currentSpeaker) {
        body.push(`@s:${currentSpeaker}|${withoutResponseParentheses(text)}`);
      } else if (["hymn", "chant", "verse", "greekmelody"].includes(kind)) {
        body.push(`@s:Χορός|${withoutResponseParentheses(text)}`);
      } else {
        body.push(text);
      }
    }
  }
  return body;
}

// Pascha, Bright Week and the leavetaking have their own beginning.
// Check the actual incipit, including any commemoration notice before it.
function hasPaschalOpening(lines) {
  const opening = lines.slice(0, 20).map(searchKey);
  return opening.some(line => line.includes("δευτε λαβετε φωσ")) ||
    (opening.some(line => line.includes("δοξα τη αγια και ομοουσιω")) &&
     opening.some(line => line.includes("χριστοσ ανεστη εκ νεκρων")));
}

export { decodeEntities, parseGreekColumn, searchKey, hasPaschalOpening };
