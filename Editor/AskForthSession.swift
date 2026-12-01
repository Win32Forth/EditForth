//
//  AskForthSession.swift
//  EditForth
//
//  Host-owned Ask Forth session file. The model never rewrites the header.
//  Earlier drafts are line-commented so INCLUDE loads only the newest section.
//  `\\` … `{` cannot wrap old drafts: any `{` ends that F-PC block comment.
//

import Foundation

enum AskForthSkill: String, CaseIterable, Identifiable {
    case explain
    case word
    case review
    case port

    var id: String { rawValue }

    var title: String {
        switch self {
        case .explain: return "Explain"
        case .word: return "Word"
        case .review: return "Review"
        case .port: return "Port"
        }
    }

    var slash: String { "/" + rawValue }

    /// Used when Library/AskForth/<skill>.txt is missing.
    var builtin: String {
        switch self {
        case .explain:
            return """
            Explain the Forth in the request. Do not write a new program.
            Name each word, give its stack effect ( before -- after ), and say what it does in a few lines.
            Copy a stack comment marked copy. If a comment is marked not inferred, say so.
            When Library context is present, use it. If a word is not in that context, say so.
            A short example belongs in a line comment, not as a new definition to INCLUDE.
            """
        case .word:
            return """
            Write one loadable Forth definition for the request.
            Prefer a single colon definition with a stack comment.
            Cells are 64-bit. Prefer CREATE / ALLOT for a buffer.
            Put the definition in one ```forth fence. Keep prose short and outside the fence.
            Match System/Reference and Sample when they were provided.
            """
        case .review:
            return """
            Review the reference file. Do not rewrite it and do not emit a replacement program.
            Comment on stack effects, undefined words, and control flow.
            Cite path:line when a line number is available.
            Put the notes in the Ask Forth reply as line comments.
            """
        case .port:
            return """
            Port the request to EditForth / 64Forth (ANS-style ITC, 64-bit cells).
            Prefer high-level Forth. Prefer CREATE / ALLOT unless the request asks for ALLOCATE.
            After boot the search order is FORTH FORTH.
            Name any word you could not map. Do not invent a word name to fill the gap.
            Return loadable Forth in a ```forth fence.
            """
        }
    }

    /// A prompt that starts with `/explain`, `/word`, `/review`, or `/port`
    /// selects that skill for this Ask. The rest of the prompt is the request.
    static func splitPrompt(_ prompt: String) -> (skill: AskForthSkill?, rest: String) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        for skill in AskForthSkill.allCases {
            let slash = skill.slash
            if trimmed.compare(slash, options: .caseInsensitive) == .orderedSame {
                return (skill, "")
            }
            guard trimmed.count > slash.count else { continue }
            let head = trimmed.prefix(slash.count)
            guard head.compare(slash, options: .caseInsensitive) == .orderedSame else { continue }
            let nextIndex = trimmed.index(trimmed.startIndex, offsetBy: slash.count)
            let next = trimmed[nextIndex]
            guard next == " " || next == "\n" || next == "\t" else { continue }
            let rest = trimmed[trimmed.index(after: nextIndex)...]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return (skill, rest)
        }
        return (nil, trimmed)
    }
}

struct AskForthPreface: Equatable {
    var text: String
    var clipped: Bool
}

struct AskForthReferenceExcerpt: Equatable {
    var text: String
    var clipped: Bool
}

enum AskForthSession {
    static let liveMarker = "\\ --- live ---"
    static let draftMarker = "\\ --- earlier draft ---"
    static let contextCap = 16_000
    /// Full text kept for the newest prompts. Older prompts become one line.
    static let recentPromptCount = 3
    static let promptLineLimit = 160
    static let promptBodyCap = 4_000
    static let referenceWindowCap = 8_000
    static let instructionCap = 4_000
    static let defaultInstructions = """
    EditForth / 64Forth rules for Ask Forth:
    - Cells are 64-bit.
    - Prefer CREATE / ALLOT for buffers.
    - Do not use ALLOCATE unless the request asks for it.
    - After boot the search order is FORTH FORTH.
    - Put loadable Forth in a ```forth fence.
    - Never write the reference file. The reply belongs in the Ask Forth session.
    """

    enum Entry: Equatable {
        case prompt(text: String, reference: String?)
        case note(String)
    }

    struct Document: Equatable {
        var entries: [Entry]
        var archive: String
        var live: String
    }

    // MARK: - Parse

    /// Header is everything before the first line that is only `{`.
    /// Body after the last `\ --- live ---` line is the live section.
    /// A legacy file with no marker treats the whole body as live.
    static func parse(_ text: String) -> Document {
        let lines = splitLines(normalizeNewlines(text))
        var header: [String] = []
        var body: [String] = []
        var sawCloser = false
        for line in lines {
            if !sawCloser && line.trimmingCharacters(in: .whitespaces) == "{" {
                sawCloser = true
                continue
            }
            if sawCloser {
                body.append(line)
            } else {
                header.append(line)
            }
        }
        guard sawCloser else {
            return Document(entries: [], archive: "", live: trimBoundingNewlines(normalizeNewlines(text)))
        }
        let entries = parseEntries(header)
        if let idx = body.lastIndex(where: { isExactMarker($0, liveMarker) }) {
            let before = body[..<idx].joined(separator: "\n")
            let after = body[body.index(after: idx)...].joined(separator: "\n")
            return Document(
                entries: entries,
                archive: trimBoundingNewlines(before),
                live: trimBoundingNewlines(after)
            )
        }
        return Document(
            entries: entries,
            archive: "",
            live: trimBoundingNewlines(body.joined(separator: "\n"))
        )
    }

    // MARK: - Render

    static func renderHeader(
        model: String,
        temperature: String,
        settingLines: [String],
        sessionReference: String?,
        entries: [Entry]
    ) -> String {
        let modelText = model.trimmingCharacters(in: .whitespacesAndNewlines)
        var lines: [String] = [
            "\\\\ Ask Forth",
            "\\ Model: \(sanitizeHeader(modelText.isEmpty ? "(none)" : modelText))",
            "\\ Temperature: \(sanitizeHeader(temperature))",
        ]
        for raw in settingLines {
            let safe = sanitizeHeader(raw.replacingOccurrences(of: "\n", with: " "))
            if safe.isEmpty { continue }
            lines.append("\\ " + safe)
        }
        lines.append("\\ Reference: \(sanitizeHeader(referenceLabel(sessionReference)))")
        lines.append("\\ Earlier drafts are line comments. INCLUDE loads only the newest section.")
        lines.append("\\")

        var promptIndex = 0
        for entry in entries {
            switch entry {
            case .prompt(let text, let reference):
                promptIndex += 1
                lines.append("\\ Prompt \(promptIndex):")
                lines.append("\\ Reference: \(sanitizeHeader(referenceLabel(reference)))")
                let parts = splitLines(normalizeNewlines(text))
                if parts.isEmpty {
                    lines.append("\\")
                } else {
                    for part in parts {
                        lines.append(storedPromptLine(part))
                    }
                }
            case .note(let note):
                lines.append(storedNoteLine(note))
            }
        }
        lines.append("{")
        return lines.joined(separator: "\n") + "\n"
    }

    /// Header plus commented archive plus the live marker. The model streams after this.
    static func renderPrefix(header: String, archive: String) -> String {
        var s = header
        if !s.hasSuffix("\n") { s += "\n" }
        let arch = trimBoundingNewlines(archive)
        if !arch.isEmpty {
            s += "\n"
            s += arch
            s += "\n"
        }
        s += "\n"
        s += liveMarker
        s += "\n"
        return s
    }

    /// Comment out one live section. Already-archived text must not be passed here.
    static func archiveLive(_ live: String) -> String {
        let core = trimBoundingNewlines(live)
        if core.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "" }
        var out: [String] = [draftMarker]
        for line in splitLines(core) {
            if line.isEmpty {
                out.append("\\")
            } else {
                out.append("\\ " + line)
            }
        }
        return out.joined(separator: "\n")
    }

    static func combineArchive(existing: String, added: String) -> String {
        let a = trimBoundingNewlines(existing)
        let b = trimBoundingNewlines(added)
        if a.isEmpty { return b }
        if b.isEmpty { return a }
        return a + "\n\n" + b
    }

    // MARK: - Model text

    /// Make a model reply safe to INCLUDE as the live section.
    /// Fenced prose becomes line comments. `\\`, `\S`, and `\\S` cannot start a word.
    /// An unclosed `(` is closed only when `closeParens` is true (final write).
    static func sanitizeLive(_ text: String, closeParens: Bool) -> String {
        let normalized = normalizeNewlines(text)
        var out = ""
        for piece in fencedPieces(normalized) {
            let rendered = piece.isCode ? sanitizeCode(piece.text) : commentProse(piece.text)
            guard !rendered.isEmpty else { continue }
            if !out.isEmpty && !out.hasSuffix("\n") { out += "\n" }
            out += rendered
        }
        if closeParens {
            out = closeUnclosedParenComments(out)
        }
        return wrapColumns(out)
    }

    /// Break long lines near 80 columns. A `\` comment continues with `\`.
    /// A `."` / `S"` / `C"` / `ABORT"` / `S\"` string stays on one line.
    static let wrapColumn = 80

    private static func wrapColumns(_ text: String, width: Int = wrapColumn) -> String {
        splitLines(text).flatMap { wrapOne($0, width: width) }.joined(separator: "\n")
    }

    private static func wrapOne(_ line: String, width: Int) -> [String] {
        if line.count <= width { return [line] }
        let indent = String(line.prefix(while: { $0 == " " || $0 == "\t" }))
        var body = Substring(line.dropFirst(indent.count))
        if body.isEmpty { return [line] }
        var lines: [String] = []
        var commenting = false
        var first = true
        while !body.isEmpty {
            let prefix = first ? indent : (commenting ? indent + "\\ " : indent)
            first = false
            let budget = max(1, width - prefix.count)
            if body.count <= budget {
                lines.append(prefix + String(body))
                break
            }
            guard let cut = wrapCut(in: body, limit: budget, width: width) else {
                lines.append(prefix + String(body))
                break
            }
            let emitted = prefix + String(body[..<cut])
            lines.append(emitted)
            body = body[cut...].drop(while: { $0 == " " || $0 == "\t" })
            if !commenting && hasLineComment(emitted) {
                commenting = true
            }
        }
        return lines
    }

    /// Index of a space where the line may break. Prefers a space at or
    /// before `limit`. Spaces inside a quoted string are not breaks.
    /// A "phrase in quotes" that fits in `width` stays on one line.
    private static func wrapCut(in source: Substring, limit: Int, width: Int) -> String.Index? {
        let glued = shortPlainQuotes(in: source, width: width)
        var index = source.startIndex
        var columns = 0
        var state = 0 // 0 code, 1 line comment, 2 quoted string
        var token = ""
        var lastBefore: String.Index?
        var firstAfter: String.Index?

        func finishToken() {
            if state == 0 {
                if token == "\\" {
                    state = 1
                } else if stringWords.contains(token) {
                    state = 2
                }
            }
            token = ""
        }

        while index < source.endIndex {
            let ch = source[index]
            if state == 2 {
                if ch == "\"" {
                    state = 0
                } else if ch == "\\" {
                    columns += 1
                    let next = source.index(after: index)
                    if next < source.endIndex {
                        columns += 1
                        index = source.index(after: next)
                        continue
                    }
                }
                columns += 1
                index = source.index(after: index)
                continue
            }
            if ch == " " || ch == "\t" {
                let opensString = state == 0 && stringWords.contains(token)
                finishToken()
                columns += 1
                index = source.index(after: index)
                // The space after ." / S" / C" / ABORT" / S\" belongs to the
                // string. Spaces inside the quotes are not breaks.
                if opensString || state == 2 { continue }
                if glued.contains(where: { $0.contains(source.index(before: index)) }) { continue }
                if columns - 1 <= limit {
                    lastBefore = source.index(before: index)
                } else if firstAfter == nil {
                    firstAfter = source.index(before: index)
                }
                continue
            }
            token.append(ch)
            columns += 1
            index = source.index(after: index)
        }
        finishToken()
        if let lastBefore { return lastBefore }
        return firstAfter
    }

    /// `"..."` spans that fit on one line. The quote inside `."` is not an opener.
    private static func shortPlainQuotes(in source: Substring, width: Int) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var index = source.startIndex
        while index < source.endIndex {
            if source[index] == "\"" {
                let previous = index == source.startIndex ? nil : source[source.index(before: index)]
                let opens = previous == nil || previous == " " || previous == "\t"
                if opens {
                    var end = source.index(after: index)
                    while end < source.endIndex && source[end] != "\"" {
                        end = source.index(after: end)
                    }
                    if end < source.endIndex {
                        end = source.index(after: end)
                        if source[index..<end].count <= width {
                            ranges.append(index..<end)
                        }
                        index = end
                        continue
                    }
                }
            }
            index = source.index(after: index)
        }
        return ranges
    }

    /// True when `line` has a whitespace-delimited `\` outside a quoted string.
    private static func hasLineComment(_ line: String) -> Bool {
        var index = line.startIndex
        var state = 0 // 0 code, 1 string
        var token = ""
        func finish() -> Bool {
            if state == 0 && token == "\\" { return true }
            if state == 0 && stringWords.contains(token) { state = 1 }
            token = ""
            return false
        }
        while index < line.endIndex {
            let ch = line[index]
            if state == 1 {
                if ch == "\"" {
                    state = 0
                } else if ch == "\\" {
                    let next = line.index(after: index)
                    if next < line.endIndex {
                        index = line.index(after: next)
                        continue
                    }
                }
                index = line.index(after: index)
                continue
            }
            if ch == " " || ch == "\t" {
                if finish() { return true }
                index = line.index(after: index)
                continue
            }
            token.append(ch)
            index = line.index(after: index)
        }
        return finish()
    }

    static func agentEnhanceNote(from transcript: String) -> String {
        var status: String?
        var depth: String?
        var search = transcript[...]
        while let range = search.range(of: "status=") {
            let after = search[range.upperBound...]
            let num = after.prefix(while: { $0 == "-" || $0.isNumber })
            if !num.isEmpty {
                status = String(num)
                if let depthRange = after.range(of: "depth=") {
                    let depthAfter = after[depthRange.upperBound...]
                    let depthNum = depthAfter.prefix(while: { $0 == "-" || $0.isNumber })
                    if !depthNum.isEmpty {
                        depth = String(depthNum)
                    }
                }
            }
            search = after
        }
        if let status, let depth {
            return "\\ Agent enhance: status=\(status) depth=\(depth)"
        }
        if transcript.contains("DONE (failed)") {
            return "\\ Agent enhance: status=failed"
        }
        if transcript.contains("DONE (ok)") {
            return "\\ Agent enhance: status=0"
        }
        return "\\ Agent enhance: status=unknown"
    }

    /// Earlier prompts and the previous live section, for a follow-up Ask.
    /// The newest prompts stay verbatim. Older prompts become one line.
    /// A long live section keeps its end, which is the Forth just written.
    static func modelPreface(entries: [Entry], previousLive: String) -> AskForthPreface {
        var clipped = false
        var parts: [String] = [
            "This continues an Ask Forth session. Reply with only the new live Forth for the new request. Do not repeat the header, earlier prompts, or earlier drafts. The host comments out the previous live section; your reply is the only Forth INCLUDE loads."
        ]
        var prompts: [(index: Int, text: String, reference: String?)] = []
        for entry in entries {
            guard case .prompt(let text, let reference) = entry else { continue }
            prompts.append((prompts.count + 1, text, reference))
        }
        if !prompts.isEmpty {
            let olderCount = max(0, prompts.count - recentPromptCount)
            let older = prompts.prefix(olderCount)
            let recent = prompts.suffix(prompts.count - olderCount)
            if !older.isEmpty {
                clipped = true
                var lines = "Earlier prompts (one line each):\n"
                for item in older {
                    lines += "\(item.index). \(oneLine(item.text, limit: promptLineLimit))\n"
                }
                parts.append(lines.trimmingCharacters(in: .newlines))
            }
            var promptBlock = ""
            for item in recent {
                if !promptBlock.isEmpty { promptBlock += "\n" }
                promptBlock += "\(item.index). "
                if let reference = item.reference, !reference.isEmpty {
                    promptBlock += "[reference: \(reference)] "
                }
                let body = clipTail(item.text, cap: promptBodyCap, note: "[earlier prompt text omitted — showing the end]\n")
                if body.clipped { clipped = true }
                promptBlock += body.text
            }
            parts.append("Earlier prompts:\n" + promptBlock)
        }
        let live = trimBoundingNewlines(previousLive)
        if !live.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let body = clipTail(live, cap: contextCap, note: "[earlier live Forth omitted — showing the end]\n")
            if body.clipped { clipped = true }
            parts.append("Previous live Forth:\n" + body.text)
        }
        return AskForthPreface(text: parts.joined(separator: "\n\n"), clipped: clipped)
    }

    /// Caret window from the reference file. The whole file is not sent.
    /// `clipped` is true only when that window itself was cut.
    /// `fileText == nil` means the buffer could not be read.
    static func referenceExcerpt(
        path: String,
        fileText: String?,
        window: String,
        startLine: Int,
        endLine: Int,
        lineCount: Int
    ) -> AskForthReferenceExcerpt {
        guard let fileText else {
            return AskForthReferenceExcerpt(
                text: "Read-only reference file could not be read: \(path)\nContinue without its contents.",
                clipped: false
            )
        }
        let intro = """
        Read-only reference file (never write this file; put suggestions only in the Ask Forth reply):
        Path: \(path)
        """
        if fileText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return AskForthReferenceExcerpt(text: intro + "\nThe file is empty.", clipped: false)
        }
        let shown = clipHead(window, cap: referenceWindowCap, note: "\n[truncated — caret excerpt continues]")
        let span = lineCount > 0 ? "Lines \(startLine)–\(endLine) of \(lineCount), around the caret:" : "Around the caret:"
        return AskForthReferenceExcerpt(
            text: intro + "\n" + span + "\n" + shown.text,
            clipped: shown.clipped
        )
    }

    /// Keep the start of a user instruction file. Rules are written at the top.
    static func cappedInstructions(_ text: String) -> (text: String, clipped: Bool) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return ("", false) }
        let shown = clipHead(trimmed, cap: instructionCap, note: "\n[truncated — instructions continue]")
        return (shown.text, shown.clipped)
    }

    static func hasEarlierDraft(_ text: String) -> Bool {
        parse(text).archive.contains(draftMarker)
    }

    /// Swap the last archived draft into the live section.
    /// The current live section becomes the new last draft.
    static func promotePreviousDraft(archive: String, live: String) -> (archive: String, live: String)? {
        let blocks = splitDrafts(archive)
        guard let last = blocks.last else { return nil }
        let restored = uncommentDraft(last)
        let earlier = blocks.dropLast().map { trimBoundingNewlines($0) }.filter { !$0.isEmpty }
        let prior = earlier.joined(separator: "\n\n")
        let newArchive = combineArchive(existing: prior, added: archiveLive(live))
        return (newArchive, restored)
    }

    /// Rewrite the body after the `{` closer. The header stays as it is.
    static func replacingBody(in text: String, archive: String, live: String) -> String {
        let lines = splitLines(normalizeNewlines(text))
        var header: [String] = []
        var sawCloser = false
        for line in lines {
            header.append(line)
            if line.trimmingCharacters(in: .whitespaces) == "{" {
                sawCloser = true
                break
            }
        }
        let liveBody = trimBoundingNewlines(live)
        let body = liveBody.isEmpty ? "" : liveBody + "\n"
        guard sawCloser else {
            return renderPrefix(header: "", archive: archive) + body
        }
        let headerText = header.joined(separator: "\n") + "\n"
        return renderPrefix(header: headerText, archive: archive) + body
    }

    /// Case-insensitive line search. Hits include a few neighboring lines.
    static func searchReference(query: String, path: String, contents: String, maxHits: Int = 8, contextLines: Int = 2) -> String {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return "Error: missing query" }
        let lines = splitLines(normalizeNewlines(contents))
        let folded = needle.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        var hits: [Int] = []
        for (index, line) in lines.enumerated() {
            let hay = line.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            if hay.contains(folded) {
                hits.append(index)
                if hits.count == maxHits { break }
            }
        }
        if hits.isEmpty {
            return "Reference: no hits for “\(needle)” in \(path)."
        }
        var blocks: [String] = []
        blocks.append("Reference search \(path) — \(hits.count) hit(s) for “\(needle)”:")
        var covered = Set<Int>()
        for hit in hits {
            let start = max(0, hit - contextLines)
            let end = min(lines.count - 1, hit + contextLines)
            var chunk = ""
            for index in start...end where !covered.contains(index) {
                covered.insert(index)
                let raw = lines[index]
                let shown = raw.count > 200 ? String(raw.prefix(200)) + "…" : raw
                let mark = index == hit ? ">" : " "
                chunk += String(format: "%@%5d| %@\n", mark, index + 1, shown)
            }
            if !chunk.isEmpty { blocks.append(chunk.trimmingCharacters(in: .newlines)) }
        }
        if hits.count == maxHits {
            blocks.append("Stopped after \(maxHits) hits.")
        }
        return blocks.joined(separator: "\n\n")
    }

    static func sessionMenuLabel(text: String, filename: String) -> String {
        let doc = parse(text)
        for entry in doc.entries {
            guard case .prompt(let prompt, _) = entry else { continue }
            let line = oneLine(prompt, limit: 72)
            if line.isEmpty { continue }
            return "\(filename) — \(line)"
        }
        return filename
    }

    static func oneLine(_ text: String, limit: Int) -> String {
        let flat = text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        if flat.count <= limit { return flat }
        return String(flat.prefix(limit)) + "…"
    }

    private static func clipTail(_ text: String, cap: Int, note: String) -> (text: String, clipped: Bool) {
        if text.count <= cap { return (text, false) }
        return (note + String(text.suffix(cap)), true)
    }

    private static func clipHead(_ text: String, cap: Int, note: String) -> (text: String, clipped: Bool) {
        if text.count <= cap { return (text, false) }
        return (String(text.prefix(cap)) + note, true)
    }

    private static func splitDrafts(_ archive: String) -> [String] {
        let lines = splitLines(normalizeNewlines(trimBoundingNewlines(archive)))
        var blocks: [[String]] = []
        var current: [String] = []
        var saw = false
        for line in lines {
            if isExactMarker(line, draftMarker) {
                if saw && !current.isEmpty {
                    blocks.append(current)
                }
                current = [line]
                saw = true
            } else if saw {
                current.append(line)
            }
        }
        if saw && !current.isEmpty { blocks.append(current) }
        return blocks.map { $0.joined(separator: "\n") }
    }

    private static func uncommentDraft(_ block: String) -> String {
        var lines = splitLines(normalizeNewlines(block))
        if let first = lines.first, isExactMarker(first, draftMarker) {
            lines.removeFirst()
        }
        let body = lines.map { line -> String in
            if line == "\\" { return "" }
            if line.hasPrefix("\\ ") { return String(line.dropFirst(2)) }
            return line
        }
        return trimBoundingNewlines(body.joined(separator: "\n"))
    }

    // MARK: - Header safety

    /// `{` ends an F-PC `\\` block comment. The header must not contain one before the closer.
    static func sanitizeHeader(_ text: String) -> String {
        normalizeNewlines(text).replacingOccurrences(of: "{", with: "(brace)")
    }

    // MARK: - Private

    private static func referenceLabel(_ path: String?) -> String {
        let trimmed = path?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "(none)" : trimmed
    }

    private static func parseEntries(_ header: [String]) -> [Entry] {
        var entries: [Entry] = []
        var i = 0
        while i < header.count {
            let line = header[i]
            if isPromptStart(line) {
                i += 1
                var reference: String?
                if i < header.count, header[i].hasPrefix("\\ Reference:") {
                    reference = parseReferenceLine(header[i])
                    i += 1
                }
                var textLines: [String] = []
                while i < header.count {
                    let current = header[i]
                    if isPromptStart(current) || isAgentNote(current) { break }
                    if let body = promptBodyLine(current) {
                        textLines.append(body)
                    }
                    i += 1
                }
                entries.append(.prompt(text: textLines.joined(separator: "\n"), reference: reference))
            } else if isAgentNote(line) {
                entries.append(.note(storedNoteLine(line)))
                i += 1
            } else {
                i += 1
            }
        }
        return entries
    }

    private static func parseReferenceLine(_ line: String) -> String? {
        let prefix = "\\ Reference:"
        guard line.hasPrefix(prefix) else { return nil }
        let value = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
        if value.isEmpty || value == "(none)" { return nil }
        return String(value)
    }

    private static func promptBodyLine(_ line: String) -> String? {
        if line == "\\" { return "" }
        if line.hasPrefix("\\ ") { return String(line.dropFirst(2)) }
        return nil
    }

    private static func isPromptStart(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let prefix = "\\ Prompt"
        guard trimmed.hasPrefix(prefix) else { return false }
        let rest = trimmed.dropFirst(prefix.count)
        if rest == ":" { return true }
        guard rest.first == " " else { return false }
        let after = rest.dropFirst()
        guard after.last == ":" else { return false }
        let number = after.dropLast()
        return !number.isEmpty && number.allSatisfy(\.isNumber)
    }

    private static func isAgentNote(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).hasPrefix("\\ Agent enhance:")
    }

    private static func storedPromptLine(_ rawLine: String) -> String {
        let safe = sanitizeHeader(rawLine).replacingOccurrences(of: "\n", with: " ")
        if safe.isEmpty { return "\\" }
        let line = "\\ " + safe
        if isPromptStart(line) || isAgentNote(line) {
            return "\\  " + safe
        }
        return line
    }

    private static func storedNoteLine(_ note: String) -> String {
        var line = note.trimmingCharacters(in: .whitespaces)
        if line.isEmpty { return "\\ Agent enhance: status=unknown" }
        if !line.hasPrefix("\\") {
            line = "\\ " + line
        }
        return sanitizeHeader(line)
    }

    private struct Piece {
        var isCode: Bool
        var text: String
    }

    private static func fencedPieces(_ text: String) -> [Piece] {
        let fence = "```"
        guard text.contains(fence) else { return [Piece(isCode: true, text: text)] }
        let parts = text.components(separatedBy: fence)
        var pieces: [Piece] = []
        for (idx, part) in parts.enumerated() {
            if idx % 2 == 0 {
                pieces.append(Piece(isCode: false, text: part))
            } else {
                var code = part
                if let newline = code.firstIndex(of: "\n") {
                    code = String(code[code.index(after: newline)...])
                } else {
                    code = ""
                }
                pieces.append(Piece(isCode: true, text: code))
            }
        }
        return pieces
    }

    private static func commentProse(_ prose: String) -> String {
        var s = prose
        if s.hasPrefix("\n") { s.removeFirst() }
        if s.hasSuffix("\n") { s.removeLast() }
        if s.isEmpty { return "" }
        return splitLines(s).map { line in
            if line.isEmpty { return "\\" }
            if line == "\\" || line.hasPrefix("\\ ") { return neutralizeMarker(line) }
            return neutralizeMarker("\\ " + line)
        }.joined(separator: "\n")
    }

    private static func sanitizeCode(_ code: String) -> String {
        if code.isEmpty { return "" }
        return splitLines(code).map { neutralizeCodeLine($0) }.joined(separator: "\n")
    }

    private static func neutralizeCodeLine(_ line: String) -> String {
        if line.isEmpty { return line }
        if isExactMarker(line, liveMarker) || isExactMarker(line, draftMarker) || firstTokenForbidden(line) {
            return "\\ " + line
        }
        return line
    }

    private static func neutralizeMarker(_ line: String) -> String {
        if isExactMarker(line, liveMarker) || isExactMarker(line, draftMarker) {
            return "\\ " + line
        }
        return line
    }

    private static func firstTokenForbidden(_ line: String) -> Bool {
        let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
        if trimmed.isEmpty { return false }
        let token = trimmed.prefix(while: { !$0.isWhitespace })
        return token == "\\\\" || token == "\\\\S" || token == "\\S"
    }

    private static func isExactMarker(_ line: String, _ marker: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces) == marker
    }

    private static let stringWords: Set<String> = [".\"", "S\"", "C\"", "ABORT\"", "S\\\""]

    /// True when a whitespace-delimited `(` or `.(` is still open.
    /// Line comments and `."` / `S"` / `C"` / `ABORT"` / `S\"` strings do not count.
    private static func parenCommentIsOpen(_ text: String) -> Bool {
        var index = text.startIndex
        var state = 0 // 0 code, 1 line comment, 2 paren, 3 string
        while index < text.endIndex {
            let ch = text[index]
            if state == 1 {
                if ch == "\n" { state = 0 }
                index = text.index(after: index)
                continue
            }
            if state == 2 {
                if ch == ")" { state = 0 }
                index = text.index(after: index)
                continue
            }
            if state == 3 {
                if ch == "\"" {
                    state = 0
                } else if ch == "\\" {
                    let next = text.index(after: index)
                    if next < text.endIndex {
                        index = text.index(after: next)
                        continue
                    }
                }
                index = text.index(after: index)
                continue
            }
            if ch == " " || ch == "\t" || ch == "\n" || ch == "\r" {
                index = text.index(after: index)
                continue
            }
            let start = index
            while index < text.endIndex {
                let c = text[index]
                if c == " " || c == "\t" || c == "\n" || c == "\r" { break }
                index = text.index(after: index)
            }
            let token = String(text[start..<index])
            if token == "\\" {
                state = 1
            } else if token == "(" || token == ".(" {
                state = 2
            } else if stringWords.contains(token) {
                state = 3
            }
        }
        return state == 2
    }

    private static func closeUnclosedParenComments(_ text: String) -> String {
        guard parenCommentIsOpen(text) else { return text }
        if text.isEmpty { return ")" }
        if text.last?.isWhitespace == true { return text + ")" }
        return text + " )"
    }

    private static func normalizeNewlines(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    private static func splitLines(_ text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    private static func trimBoundingNewlines(_ text: String) -> String {
        var t = text
        while t.first == "\n" { t.removeFirst() }
        while t.last == "\n" { t.removeLast() }
        return t
    }
}

#if ASKFORTH_SESSION_TEST
@main
enum AskForthSessionTestMain {
    static func main() {
        var failed = 0
        func check(_ name: String, _ cond: Bool, _ detail: String = "") {
            if cond {
                print("ok \(name)")
            } else {
                failed += 1
                print("FAIL \(name) \(detail)")
            }
        }

        let header = AskForthSession.renderHeader(
            model: "gemma{4}",
            temperature: "0.30",
            settingLines: ["Include Library context: on"],
            sessionReference: "/tmp/foo{bar}.fth",
            entries: [
                .prompt(text: "use { until }\nPrompt 1:\nAgent enhance: nope", reference: nil),
                .note("\\ Agent enhance: status=0 depth=2"),
                .prompt(text: "add a word", reference: "/Users/me/Library/Sample/hi.fth"),
            ]
        )
        let braceLines = header.split(separator: "\n", omittingEmptySubsequences: false).filter { $0.contains("{") }
        check("header has one brace", braceLines.count == 1 && braceLines[0] == "{", header)
        check("brace rewritten", header.contains("(brace)") && header.contains("gemma(brace)4"))

        let prefix = AskForthSession.renderPrefix(header: header, archive: "")
        let file1 = prefix + ": ONE  1 ;\n"
        let doc1 = AskForthSession.parse(file1)
        check("prompt count", doc1.entries.count == 3)
        if case .prompt(let text, let reference) = doc1.entries[0] {
            check("brace in prompt", text.contains("(brace)") && !text.contains("{"), text)
            check("escaped prompt line", text.contains("Prompt 1:"), text)
            check("escaped agent line", text.contains("Agent enhance: nope"), text)
            check("nil reference", reference == nil)
        } else {
            check("first entry prompt", false)
        }
        if case .note(let note) = doc1.entries[1] {
            check("note kept", note.contains("status=0") && note.contains("depth=2"), note)
        } else {
            check("note entry", false)
        }
        check("live one", doc1.live == ": ONE  1 ;", doc1.live)
        check("no archive yet", doc1.archive.isEmpty)

        let archived = AskForthSession.archiveLive(doc1.live)
        check("archive prefixes", archived.contains("\\ : ONE  1 ;"), archived)
        check("archive marker", archived.hasPrefix(AskForthSession.draftMarker))
        let emptyLine = AskForthSession.archiveLive(": A ;\n\n: B { ;\n")
        check("empty becomes comment", emptyLine.contains("\\\n\\ : B"), emptyLine)
        check("brace in archive stays commented", emptyLine.contains("\\ : B { ;"))

        let combined = AskForthSession.combineArchive(existing: archived, added: AskForthSession.archiveLive(": TWO  2 ;"))
        let header2 = AskForthSession.renderHeader(
            model: "gemma",
            temperature: "0.30",
            settingLines: [],
            sessionReference: nil,
            entries: doc1.entries
        )
        let file2 = AskForthSession.renderPrefix(header: header2, archive: combined) + ": THREE  3 ;\n"
        let doc2 = AskForthSession.parse(file2)
        check("live is newest", doc2.live == ": THREE  3 ;", doc2.live)
        check("archive keeps both", doc2.archive.contains(": ONE") && doc2.archive.contains(": TWO"), doc2.archive)
        check("archive not triple commented", !doc2.archive.contains("\\ \\ \\"), doc2.archive)
        let braceArchive = AskForthSession.archiveLive(": B { ;")
        let braceFile = AskForthSession.renderPrefix(header: header2, archive: braceArchive) + ": NEW ;\n"
        let braceDoc = AskForthSession.parse(braceFile)
        check("brace draft kept", braceDoc.archive.contains("\\ : B { ;"), braceDoc.archive)
        check("brace draft does not end header", braceDoc.live == ": NEW ;", braceDoc.live)

        let legacy = """
        \\\\ Ask Forth
        \\ Model: old
        \\
        \\ Prompt:
        \\ hello { there
        {

        : LEGACY  1 ;
        """
        let old = AskForthSession.parse(legacy)
        check("legacy prompt", old.entries.count == 1)
        if case .prompt(let text, _) = old.entries.first {
            check("legacy prompt text", text == "hello { there", text)
        }
        check("legacy live", old.live == ": LEGACY  1 ;", old.live)

        let fenced = AskForthSession.sanitizeLive(
            "Note\n```forth\n: DOUBLE ( n -- n )  2* ;\n```\nDone\n",
            closeParens: true
        )
        check("fence code kept", fenced.contains(": DOUBLE ( n -- n )  2* ;"), fenced)
        check("fence prose commented", fenced.contains("\\ Note") && fenced.contains("\\ Done"), fenced)
        check("fence markers gone", !fenced.contains("```"), fenced)

        let danger = AskForthSession.sanitizeLive(
            "\\\\ this swallows\n: OK ;\n\\S stop\n  \\\\S also\n\\ --- live ---\n",
            closeParens: true
        )
        check("block comment prefixed", danger.contains("\\ \\\\ this swallows"), danger)
        check("stop prefixed", danger.contains("\\ \\S stop"), danger)
        check("stop2 prefixed", danger.contains("\\   \\\\S also"), danger)
        check("marker neutralized", danger.contains("\\ \\ --- live ---"), danger)
        check("ok word stays", danger.contains(": OK ;"), danger)

        let closedSrc = ": FOO ( n -- n ) 2* ;\n"
        let closed = AskForthSession.sanitizeLive(closedSrc, closeParens: true)
        check("closed paren untouched", closed == closedSrc, closed)
        let open = AskForthSession.sanitizeLive(": FOO ( n -- n  2* ;", closeParens: true)
        check("open paren closed", open.hasSuffix(")"), open)
        let commentedSrc = "\\ ( unclosed\n: OK ;\n"
        let commented = AskForthSession.sanitizeLive(commentedSrc, closeParens: true)
        check("line comment hides paren", commented == commentedSrc, commented)
        let stringSrc = ".\" (not a comment\" )\n"
        let stringed = AskForthSession.sanitizeLive(stringSrc, closeParens: true)
        check("string hides paren", stringed == stringSrc, stringed)
        let dotted = AskForthSession.sanitizeLive(".( hi there\n", closeParens: true)
        check("dot paren closed", dotted.hasSuffix(")"), dotted)
        let streaming = AskForthSession.sanitizeLive(": FOO ( n --", closeParens: false)
        check("stream leaves paren", streaming == ": FOO ( n --", streaming)
        let longLine = String(repeating: "A", count: 120)
        let kept = AskForthSession.sanitizeLive(longLine, closeParens: true)
        check("long token stays", kept == longLine, "count \(kept.count)")
        let sentence = "BANNER-DEMO displays a message on the console and waits for a key press. It repeatedly prints the message WELCOME and then more words follow here."
        let wrapped = AskForthSession.sanitizeLive(sentence, closeParens: true)
        let wrappedLines = wrapped.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        check("wraps near 80", wrappedLines.allSatisfy { $0.count <= 80 }, wrapped)
        check("wrap keeps words", wrapped.replacingOccurrences(of: "\n", with: " ") == sentence, wrapped)
        let comment = "\\ " + String(repeating: "word ", count: 30)
        let wrappedComment = AskForthSession.sanitizeLive(comment.trimmingCharacters(in: .whitespaces), closeParens: true)
        let commentLines = wrappedComment.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        check("comment stays commented", commentLines.allSatisfy { $0.hasPrefix("\\") }, wrappedComment)
        check("comment lines fit", wrappedComment.split(separator: "\n").allSatisfy { $0.count <= 80 }, wrappedComment)
        let code = ": T ( n -- n )  2* ; \\ " + String(repeating: "note ", count: 20)
        let wrappedCode = AskForthSession.sanitizeLive(code.trimmingCharacters(in: .whitespaces), closeParens: true)
        let codeLines = wrappedCode.split(separator: "\n").map(String.init)
        check("code first line kept", codeLines[0].contains(": T"), wrappedCode)
        check("comment continuation", codeLines.dropFirst().allSatisfy { $0.trimmingCharacters(in: .whitespaces).hasPrefix("\\") }, wrappedCode)
        let string = ".\" " + String(repeating: "WELCOME ", count: 12) + "\""
        let wrappedString = AskForthSession.sanitizeLive(string, closeParens: true)
        check("string not split", wrappedString == string, wrappedString)
        let quoted = "It prints \"BANNER finished.\" after the other large words have already filled the line and need a break."
        let wrappedQuoted = AskForthSession.sanitizeLive(quoted, closeParens: true)
        check("quoted phrase stays whole", wrappedQuoted.contains("\"BANNER finished.\""), wrappedQuoted)
        check("quoted lines fit", wrappedQuoted.split(separator: "\n").allSatisfy { $0.count <= 80 }, wrappedQuoted)

        let note = AskForthSession.agentEnhanceNote(from: """
        [64Forth agent] status=-1 depth=3
        [64Forth agent] status=0 depth=1
        [64Forth agent] DONE (ok)
        """)
        check("last status", note == "\\ Agent enhance: status=0 depth=1", note)

        let preface = AskForthSession.modelPreface(
            entries: [.prompt(text: "first", reference: "/tmp/a.fth")],
            previousLive: ": ONE  1 ;"
        )
        check("preface has prompt", preface.text.contains("1. [reference: /tmp/a.fth] first"), preface.text)
        check("preface has live", preface.text.contains(": ONE  1 ;"))
        check("short preface not clipped", !preface.clipped)

        let oldPrompt = "OLDPROMPT " + String(repeating: "x", count: 400)
        let longLive = String(repeating: "A", count: AskForthSession.contextCap) + "TAIL"
        let longPreface = AskForthSession.modelPreface(
            entries: [
                .prompt(text: oldPrompt, reference: nil),
                .prompt(text: "second", reference: nil),
                .prompt(text: "third", reference: nil),
                .prompt(text: "fourth", reference: nil),
            ],
            previousLive: longLive
        )
        check("preface clipped", longPreface.clipped)
        check("keeps live tail", longPreface.text.contains("TAIL"), String(longPreface.text.suffix(20)))
        check("drops live head", !longPreface.text.contains(String(repeating: "A", count: AskForthSession.contextCap)))
        check("older prompt is one line", longPreface.text.contains("Earlier prompts (one line each):"), longPreface.text)
        check("older prompt not full", !longPreface.text.contains(oldPrompt), "old prompt leaked")
        check("recent prompt kept", longPreface.text.contains("4. fourth"))

        let missing = AskForthSession.referenceExcerpt(
            path: "/tmp/missing.fth",
            fileText: nil,
            window: "",
            startLine: 0,
            endLine: 0,
            lineCount: 0
        )
        check("missing reference", missing.text.contains("could not be read"))
        let window = "LINE"
        let big = AskForthSession.referenceExcerpt(
            path: "/tmp/a.fth",
            fileText: String(repeating: "Z", count: 20_000),
            window: window,
            startLine: 10,
            endLine: 12,
            lineCount: 400
        )
        check("reference is the window", big.text.contains("LINE") && big.text.contains("Lines 10–12 of 400"), big.text)
        check("reference omits the file", !big.text.contains(String(repeating: "Z", count: 20)), big.text)
        check("window not a clip", !big.clipped)
        let cut = AskForthSession.referenceExcerpt(
            path: "/tmp/a.fth",
            fileText: "full",
            window: String(repeating: "Q", count: AskForthSession.referenceWindowCap + 50),
            startLine: 1,
            endLine: 2,
            lineCount: 2
        )
        check("window clipped", cut.clipped && cut.text.contains("caret excerpt continues"))

        let rules = AskForthSession.cappedInstructions(String(repeating: "R", count: 5_000))
        check("instructions clipped", rules.clipped && rules.text.hasPrefix("RRR") && rules.text.contains("instructions continue"))

        let draftFile = AskForthSession.renderPrefix(header: header2, archive: combined) + ": THREE  3 ;\n"
        check("has draft", AskForthSession.hasEarlierDraft(draftFile))
        let promoted = AskForthSession.promotePreviousDraft(
            archive: AskForthSession.parse(draftFile).archive,
            live: AskForthSession.parse(draftFile).live
        )
        check("promoted", promoted != nil)
        if let promoted {
            check("restored last draft", promoted.live.contains(": TWO  2 ;"), promoted.live)
            check("live became draft", promoted.archive.contains("\\ : THREE  3 ;"), promoted.archive)
            let swapped = AskForthSession.replacingBody(in: draftFile, archive: promoted.archive, live: promoted.live)
            let swappedDoc = AskForthSession.parse(swapped)
            check("swap live", swappedDoc.live.contains(": TWO  2 ;"), swappedDoc.live)
            check("swap still has one", swappedDoc.archive.contains(": ONE"), swappedDoc.archive)
        }
        let emptyDraft = AskForthSession.archiveLive(": A ;\n\n: B { ;")
        let round = AskForthSession.promotePreviousDraft(archive: emptyDraft, live: ": NOW ;")
        check("uncomment empty line", round?.live == ": A ;\n\n: B { ;", round?.live ?? "")

        let found = AskForthSession.searchReference(
            query: "dup",
            path: "/tmp/a.fth",
            contents: ": DEMO\n  DUP\n  +\n;\n"
        )
        check("search hits dup", found.contains(">    2|") && found.contains("DUP"), found)
        check("search misses", AskForthSession.searchReference(query: "swap", path: "/tmp/a.fth", contents: "DUP").contains("no hits"))

        let explained = AskForthSkill.splitPrompt("  /explain  what does DUP do")
        check("slash explain", explained.skill == .explain && explained.rest == "what does DUP do", explained.rest)
        let worded = AskForthSkill.splitPrompt("/word\nmake a word")
        check("slash word", worded.skill == .word && worded.rest == "make a word", worded.rest)
        let plain = AskForthSkill.splitPrompt("explain DUP")
        check("no slash", plain.skill == nil && plain.rest == "explain DUP")
        let porting = AskForthSkill.splitPrompt("/porting the file")
        check("slash boundary", porting.skill == nil)
        let label = AskForthSession.sessionMenuLabel(text: file1, filename: "AskForth-1.fth")
        check("menu label", label.contains("AskForth-1.fth") && label.contains("use (brace)"), label)

        if failed != 0 {
            print("\(failed) failed")
            exit(1)
        }
        print("all ok")
    }
}
#endif

