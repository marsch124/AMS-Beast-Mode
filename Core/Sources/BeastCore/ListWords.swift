import Foundation

/// 0.7: turns words into a new list (a `ListDraft`) — what the owner said ("Talk it in") or the lines read off a
/// photo of a paper list ("From a photo"). Pure rules, no sound or pictures here.
public enum ListWords {

    // MARK: - Talk it in

    /// "Morning list. Make the bed, 3 minutes. Push-ups, 5 minutes." → a list named "Morning" with two tasks.
    /// The words may come with or without full stops and commas.
    public static func fromSpeech(_ text: String) -> ListDraft {
        var tokens = tokenize(text)
        // Leading filler and breaks ("Okay, um, …") are not part of anything.
        while let t = tokens.first, t.isBreak || fillers.contains(t.low) { tokens.removeFirst() }
        let (name, rest) = takeName(tokens)
        return ListDraft(name: name, items: tasks(from: rest))
    }

    struct Token: Equatable {
        let word: String
        var isBreak: Bool { word.isEmpty }
        var low: String { word.lowercased() }
        static let stop = Token(word: "")
    }

    /// Words and breaks (a full stop, comma, question mark, line end …). Hyphens and apostrophes stay in a word;
    /// a dot between two digits stays too ("1.5").
    static func tokenize(_ text: String) -> [Token] {
        var out: [Token] = []
        var word = ""
        let chars = Array(text)
        func flush() { if !word.isEmpty { out.append(Token(word: word)); word = "" } }
        for (i, c) in chars.enumerated() {
            if c.isLetter || c.isNumber || c == "-" || c == "'" || c == "’" {
                word.append(c)
            } else if (c == "." || c == ","), let p = word.last, p.isNumber, i + 1 < chars.count, chars[i + 1].isNumber {
                word.append(".")
            } else if ".,;:!?\n\r—–…".contains(c) {
                flush()
                if out.last?.isBreak == false { out.append(.stop) }
            } else {
                flush()
            }
        }
        flush()
        return out
    }

    static let fillers: Set<String> = ["okay", "ok", "um", "umm", "uh", "er", "erm", "so", "first", "firstly", "and", "then",
                                       "next", "also", "finally", "lastly", "well", "right", "alright", "now"]
    private static let nameFillers: Set<String> = ["new", "a", "the", "my"]

    /// The list's name: the words before "list" when "list" is among the first six words ("Morning attack list …"),
    /// or the words after "list called" up to a break ("New list called Garage raid. …"). No name → "".
    static func takeName(_ tokens: [Token]) -> (String, [Token]) {
        var words = 0
        for (i, t) in tokens.enumerated() {
            if t.isBreak { return ("", tokens) }
            words += 1
            if words > 6 { return ("", tokens) }
            guard t.low == "list" || t.low == "list's" else { continue }
            let after = i + 1
            if after < tokens.count, ["called", "named"].contains(tokens[after].low) {
                // "list called X" — X runs up to the next break.
                guard let end = tokens[(after + 1)...].firstIndex(where: { $0.isBreak }) else {
                    return ("", Array(tokens[(after + 1)...]))
                }
                let name = tokens[(after + 1)..<end].map(\.word).joined(separator: " ")
                return (capitalized(name), Array(tokens[end...]))
            }
            // "a to-do list for 5 minutes" is a task, not a name.
            var probe = after
            if probe < tokens.count, tokens[probe].low == "for" { probe += 1 }
            if minutesPhrase(tokens, at: probe) != nil { return ("", tokens) }
            var nameWords = tokens[..<i].map(\.word)
            while let f = nameWords.first, nameFillers.contains(f.lowercased()) || fillers.contains(f.lowercased()) { nameWords.removeFirst() }
            return (capitalized(nameWords.joined(separator: " ")), Array(tokens[after...]))
        }
        return ("", tokens)
    }

    /// Cuts the words into tasks: at breaks, at "then", "and then", "next", "after that", and after a minutes phrase.
    static func tasks(from tokens: [Token]) -> [ListDraft.Item] {
        var items: [(words: [String], minutes: Int?)] = []
        var current: [String] = []
        // Set when the task before may still take minutes said after a break ("Make the bed, 3 minutes.").
        var lastOpen = false

        func close(minutes: Int?) {
            let words = trimmed(current)
            current = []
            if words.isEmpty {
                if let m = minutes, lastOpen, !items.isEmpty { items[items.count - 1].minutes = m; lastOpen = false }
                return
            }
            items.append((words, minutes))
            lastOpen = minutes == nil
        }

        var i = 0
        while i < tokens.count {
            let t = tokens[i]
            if t.isBreak { close(minutes: nil); i += 1; continue }
            if let (m, len) = minutesPhrase(tokens, at: i) {
                close(minutes: m)
                i += len
                continue
            }
            let low = t.low
            if low == "then" { close(minutes: nil); i += 1; continue }
            if low == "after", i + 1 < tokens.count, tokens[i + 1].low == "that" { close(minutes: nil); i += 2; continue }
            if low == "next", !["the", "a", "my", "this", "that", "your", "our", "his", "her"].contains(current.last?.lowercased() ?? "") {
                close(minutes: nil); i += 1; continue
            }
            current.append(t.word)
            i += 1
        }
        close(minutes: nil)
        return items.map { ListDraft.Item(capitalized($0.words.joined(separator: " ")), $0.minutes ?? ListDraft.defaultMinutes) }
    }

    /// Drops filler at the start and "and", "then", "for" … at the end.
    private static func trimmed(_ words: [String]) -> [String] {
        var w = words
        while let f = w.first, fillers.contains(f.lowercased()) { w.removeFirst() }
        while let l = w.last, ["and", "then", "for", "so", "um", "uh", "of", "about", "around"].contains(l.lowercased()) { w.removeLast() }
        return w
    }

    // MARK: Minutes in spoken words

    private static let units: [String: Int] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17,
        "eighteen": 18, "nineteen": 19,
    ]
    private static let tens: [String: Int] = ["twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90]
    private static let minuteWords: Set<String> = ["minute", "minutes", "min", "mins"]
    private static let hourWords: Set<String> = ["hour", "hours", "hr", "hrs"]

    /// A number at `i`: digits ("3", "1.5"), words ("five", "twenty five", "twenty-five"), or "a"/"an" (= 1).
    /// Returns the number and how many words it took.
    private static func number(_ t: [Token], at i: Int) -> (Double, Int)? {
        guard i < t.count, !t[i].isBreak else { return nil }
        let w = t[i].low
        if let d = Double(w) { return d.isFinite ? (d, 1) : nil }
        if w == "a" || w == "an" { return (1, 1) }
        let parts = w.split(separator: "-").map(String.init)
        if parts.count == 2, let a = tens[parts[0]], let b = units[parts[1]], b < 10 { return (Double(a + b), 1) }
        if let u = units[w] { return (Double(u), 1) }
        if let a = tens[w] {
            if i + 1 < t.count, let b = units[t[i + 1].low], b < 10 { return (Double(a + b), 2) }
            return (Double(a), 1)
        }
        return nil
    }

    private static func words(_ t: [Token], at i: Int, _ expected: [String]) -> Bool {
        guard i + expected.count <= t.count else { return false }
        for (k, e) in expected.enumerated() where t[i + k].low != e { return false }
        return true
    }

    /// A minutes phrase at `i` ("3 minutes", "five min", "half an hour", "an hour and a half" …): minutes (1…120)
    /// and how many words it took.
    static func minutesPhrase(_ t: [Token], at i: Int) -> (Int, Int)? {
        guard i < t.count, !t[i].isBreak else { return nil }
        // "3min", "10m"
        let w = t[i].low
        if let r = w.range(of: #"^(\d+(?:\.\d+)?)(m|min|mins|minutes?)$"#, options: .regularExpression), r == w.startIndex..<w.endIndex {
            guard let d = Double(w.prefix { $0.isNumber || $0 == "." }), let m = clampedMinutes(d) else { return nil }
            return (m, 1)
        }
        if let r = w.range(of: #"^(\d+(?:\.\d+)?)(h|hr|hrs|hours?)$"#, options: .regularExpression), r == w.startIndex..<w.endIndex {
            guard let d = Double(w.prefix { $0.isNumber || $0 == "." }), let m = clampedMinutes(d * 60) else { return nil }
            return (m, 1)
        }
        for lead in [["half", "an", "hour"], ["half", "a", "hour"], ["a", "half", "hour"], ["half", "hour"]] where words(t, at: i, lead) {
            return (30, lead.count)
        }
        for lead in [["a", "quarter", "of", "an", "hour"], ["quarter", "of", "an", "hour"], ["a", "quarter", "hour"], ["quarter", "hour"]] where words(t, at: i, lead) {
            return (15, lead.count)
        }
        guard let (n, len) = number(t, at: i) else { return nil }
        var j = i + len
        // "one and a half hours"
        if words(t, at: j, ["and", "a", "half"]), j + 3 < t.count, hourWords.contains(t[j + 3].low) {
            guard let m = clampedMinutes((n + 0.5) * 60) else { return nil }
            return (m, len + 4)
        }
        guard j < t.count else { return nil }
        let unit = t[j].low
        if minuteWords.contains(unit) {
            guard let m = clampedMinutes(n) else { return nil }
            return (m, len + 1)
        }
        if hourWords.contains(unit) {
            j += 1
            var m = n * 60
            if words(t, at: j, ["and", "a", "half"]) { m += 30; j += 3 }
            else if words(t, at: j, ["and", "half"]) { m += 30; j += 2 }
            guard let c = clampedMinutes(m) else { return nil }
            return (c, j - i)
        }
        return nil
    }

    // MARK: - From a photo

    /// One line = one task. List marks at the start go ("1.", "-", "•", "[ ]" …); minutes at the end or the start
    /// are read ("Make bed 5", "Make bed – 5 min", "(10m)", "5 min make bed", "Sweep 1h", "1.5 h").
    /// The first line is the name when it ends with ":" or is the only line written in capitals.
    public static func fromLines(_ lines: [String]) -> ListDraft {
        let kept = lines.map { stripMarks($0) }.filter { letters($0) >= 2 }
        guard let first = kept.first else { return ListDraft() }
        var name = ""
        var rest = kept
        if first.hasSuffix(":") {
            name = String(first.dropLast()).trimmingCharacters(in: .whitespaces)
            rest.removeFirst()
        } else if kept.count > 1, isCapitals(first), kept.dropFirst().allSatisfy({ !isCapitals($0) }) {
            name = capitalized(first.lowercased())
            rest.removeFirst()
        }
        let items = rest.map { line -> ListDraft.Item in
            let (task, minutes) = minutesOfLine(line)
            return ListDraft.Item(capitalized(task), minutes ?? ListDraft.defaultMinutes)
        }.filter { letters($0.name) >= 2 }
        return ListDraft(name: name, items: items)
    }

    private static func letters(_ s: String) -> Int { s.filter(\.isLetter).count }
    private static func isCapitals(_ s: String) -> Bool {
        let l = s.filter(\.isLetter)
        return l.count >= 2 && l == l.uppercased() && l != l.lowercased()
    }

    private static let markPattern = #"^\s*(?:\d{1,2}[.)](?!\d)|[-–—•*·▪●○◦☐□■✓✔]|\[\s*[xX✓✔]?\s*\])\s*"#

    static func stripMarks(_ line: String) -> String {
        var s = line.trimmingCharacters(in: .whitespacesAndNewlines)
        while let r = s.range(of: markPattern, options: .regularExpression), !r.isEmpty {
            s.removeSubrange(r)
        }
        return s.trimmingCharacters(in: .whitespaces)
    }

    private static let unitPart = #"(h|hr|hrs|hour|hours|m|min|mins|minute|minutes|')"#

    /// The task's words and its minutes, if the line has them.
    static func minutesOfLine(_ line: String) -> (String, Int?) {
        let s = line.trimmingCharacters(in: .whitespaces)
        let tidyEnds = CharacterSet(charactersIn: " -–—:,.;()").union(.whitespaces)
        // At the end: "Make bed 5", "Make bed – 5 min", "Make bed (10m)", "Sweep 1.5 h".
        let end = #"(?:^|[\s\-–—:,(])\(?\s*(\d+(?:[.,]\d+)?)\s*"# + unitPart + #"?\.?\s*\)?\s*$"#
        if let r = s.range(of: end, options: [.regularExpression, .caseInsensitive]) {
            let tail = String(s[r])
            let task = String(s[..<r.lowerBound]).trimmingCharacters(in: tidyEnds)
            if letters(task) >= 2, let m = minutes(in: tail, bareMustFit: true) { return (task, m) }
        }
        // At the start, with a unit: "5 min make bed", "(10m) Sweep".
        let start = #"^\(?\s*(\d+(?:[.,]\d+)?)\s*"# + unitPart + #"\.?\s*\)?[\s\-–—:,.]+"#
        if let r = s.range(of: start, options: [.regularExpression, .caseInsensitive]) {
            let head = String(s[r])
            let task = String(s[r.upperBound...]).trimmingCharacters(in: tidyEnds)
            if letters(task) >= 2, let m = minutes(in: head, bareMustFit: false) { return (task, m) }
        }
        return (s.trimmingCharacters(in: tidyEnds), nil)
    }

    /// Reads "5", "5 min", "10m", "1h", "1.5 h" out of a short piece. A bare number counts only when 1…120.
    private static func minutes(in piece: String, bareMustFit: Bool) -> Int? {
        let p = piece.lowercased()
        guard let nr = p.range(of: #"\d+(?:[.,]\d+)?"#, options: .regularExpression),
              let n = Double(p[nr].replacingOccurrences(of: ",", with: ".")), n.isFinite else { return nil }
        let after = p[nr.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " .)"))
        let isHours = after.hasPrefix("h")
        let hasUnit = isHours || after.hasPrefix("m") || after.hasPrefix("'")
        if !hasUnit {
            guard bareMustFit, n == n.rounded(), n >= 1, n <= Double(Limits.maxMinutes) else { return nil }
            return Int(n)
        }
        let m = isHours ? n * 60 : n
        guard m > 0 else { return nil }
        return clampedMinutes(m)
    }

    /// Minutes as a whole number 1…120; nil for "nan" or "infinity". Clamped BEFORE it becomes an Int,
    /// so a huge number ("1000000000000000000000000m") can never crash.
    static func clampedMinutes(_ m: Double) -> Int? {
        guard m.isFinite else { return nil }
        return Int(min(max(m.rounded(), 1), Double(Limits.maxMinutes)))
    }

    /// First letter a capital, the rest as written.
    static func capitalized(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        guard let f = t.first else { return "" }
        return f.uppercased() + t.dropFirst()
    }
}
