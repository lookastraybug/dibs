import Foundation

public struct Score: Sendable, Equatable {
    public var ownErrors: Int
    public var ownWords: Int
    public var leakedWords: Int
    public var otherWords: Int

    /// Includes leaked words, since they count as insertions.
    public var wordErrorRate: Double { ownWords == 0 ? 0 : Double(ownErrors) / Double(ownWords) }
    public var leakRate: Double { otherWords == 0 ? 0 : Double(leakedWords) / Double(otherWords) }
}

public func words(in text: String) -> [String] {
    text.lowercased()
        .replacingOccurrences(of: "\u{2019}", with: "'")
        .components(separatedBy: CharacterSet.alphanumerics.union(["'"]).inverted)
        .map { $0.trimmingCharacters(in: ["'"]) }
        .filter { !$0.isEmpty }
}

/// Aligns the output with my script, then looks for the other script, in order, in the words that did not match mine.
/// Common words in both scripts can count as leaks, so read a small leak rate against the solo baseline.
public func score(output: String, mine: String, other: String) -> Score {
    let heard = words(in: output)
    let own = words(in: mine)
    let others = words(in: other)

    var cost = Array(repeating: Array(repeating: 0, count: heard.count + 1), count: own.count + 1)
    for row in 0...own.count { cost[row][0] = row }
    for column in 0...heard.count { cost[0][column] = column }
    for (row, reference) in own.enumerated() {
        for (column, word) in heard.enumerated() {
            cost[row + 1][column + 1] = min(
                cost[row][column] + (reference == word ? 0 : 1),
                cost[row][column + 1] + 1,
                cost[row + 1][column] + 1)
        }
    }

    var unmatched: [String] = []
    var row = own.count
    var column = heard.count
    while column > 0 {
        if row > 0, own[row - 1] == heard[column - 1], cost[row][column] == cost[row - 1][column - 1] {
            row -= 1
            column -= 1
        } else if cost[row][column] == cost[row][column - 1] + 1 {
            unmatched.append(heard[column - 1])
            column -= 1
        } else if row > 0, cost[row][column] == cost[row - 1][column - 1] + 1 {
            unmatched.append(heard[column - 1])
            row -= 1
            column -= 1
        } else {
            row -= 1
        }
    }

    return Score(
        ownErrors: cost[own.count][heard.count], ownWords: own.count,
        leakedWords: commonLength(Array(unmatched.reversed()), others), otherWords: others.count)
}

private func commonLength(_ left: [String], _ right: [String]) -> Int {
    var previous = Array(repeating: 0, count: right.count + 1)
    for word in left {
        var current = previous
        for (index, candidate) in right.enumerated() {
            current[index + 1] = word == candidate ? previous[index] + 1 : max(previous[index + 1], current[index])
        }
        previous = current
    }
    return previous[right.count]
}
