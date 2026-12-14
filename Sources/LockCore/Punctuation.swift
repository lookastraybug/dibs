import Foundation

/// Gives `text` the capitals and punctuation of `model`, another transcript of the same audio that has them.
/// Only the look changes: no word is ever added, removed or replaced, so nothing of `model` can leak in.
public func punctuate(_ text: String, like model: String) -> String {
    var typed = text.split(separator: " ").map(String.init)
    guard !typed.isEmpty else { return "" }
    let marked = model.split(separator: " ").map(Marked.init).filter { !$0.plain.isEmpty }
    let pairs = align(typed.map(bare), marked.map(\.plain))

    var startsSentence = true
    for index in typed.indices {
        let place = pairs[index]
        if typed[index] == "i" || typed[index].hasPrefix("i'") || startsSentence {
            typed[index] = typed[index].prefix(1).uppercased() + typed[index].dropFirst()
        } else if let place, marked[place].plain == bare(typed[index]), place > 0, !marked[place - 1].endsSentence {
            // A capital at the start of a sentence says nothing about the word itself.
            typed[index] = marked[place].word
        }
        startsSentence = false
        guard index < typed.count - 1 else { break }
        guard let place else { continue }

        // A mark counts only if the same words follow it. Otherwise someone else's words may have been in between.
        let next = pairs[(index + 1)...].lazy.compactMap(\.self).first
        guard next.map({ $0 - place <= 2 }) ?? true else { continue }
        typed[index] += marked[place].mark
        startsSentence = marked[place].endsSentence
    }
    let last = pairs[typed.count - 1].map { marked[$0].mark } ?? ""
    return typed.joined(separator: " ") + (".?!".contains(last) && !last.isEmpty ? last : ".")
}

/// A word and the mark after it.
private struct Marked {
    var word: String, mark: String, plain: String
    var endsSentence: Bool { mark == "." || mark == "?" || mark == "!" }

    init(_ raw: Substring) {
        let end = raw.lastIndex { $0.isLetter || $0.isNumber }.map(raw.index(after:)) ?? raw.startIndex
        word = String(raw[..<end].drop { !$0.isLetter && !$0.isNumber })
        mark = raw[end...].first { ".,?!:;".contains($0) }.map(String.init) ?? ""
        plain = bare(word)
    }
}

private func bare(_ word: String) -> String {
    word.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").filter { $0.isLetter || $0.isNumber || $0 == "'" }
}

/// For each word on the left, the place of its partner on the right. Words that merely sound alike can be partners too.
private func align(_ left: [String], _ right: [String]) -> [Int?] {
    var cost = [[Double]](repeating: [Double](repeating: 0, count: right.count + 1), count: left.count + 1)
    for row in 0...left.count { cost[row][0] = Double(row) }
    for column in 0...right.count { cost[0][column] = Double(column) }
    func price(_ row: Int, _ column: Int) -> Double {
        left[row] == right[column] ? 0 : areAlike(left[row], right[column]) ? 0.8 : .infinity
    }
    for row in left.indices {
        for column in right.indices {
            cost[row + 1][column + 1] = min(
                cost[row][column] + price(row, column), cost[row][column + 1] + 1, cost[row + 1][column] + 1)
        }
    }
    var pairs = [Int?](repeating: nil, count: left.count)
    var row = left.count, column = right.count
    while row > 0, column > 0 {
        if cost[row][column] == cost[row - 1][column - 1] + price(row - 1, column - 1) {
            (row, column) = (row - 1, column - 1)
            pairs[row] = column
        } else if cost[row][column] == cost[row - 1][column] + 1 {
            row -= 1
        } else {
            column -= 1
        }
    }
    // One odd word each between the same neighbors is the same word, heard differently.
    for index in pairs.indices.dropFirst().dropLast() where pairs[index] == nil {
        if let before = pairs[index - 1], pairs[index + 1] == before + 2 { pairs[index] = before + 1 }
    }
    return pairs
}

private func areAlike(_ a: String, _ b: String) -> Bool {
    let longest = max(a.count, b.count)
    return longest > 2 && a.commonPrefix(with: b).count * 2 >= longest
}
