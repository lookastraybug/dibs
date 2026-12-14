/// Cuts one speaker's time into phrases: at every pause, and after a few seconds without one.
/// The ranges have to be in order.
public func phrases(of ranges: [Range<Int>], pause: Double = 0.25, longest: Double = 4) -> [Range<Int>] {
    let gap = Int(pause * Double(AudioClip.sampleRate))
    var joined: [Range<Int>] = []
    for range in ranges {
        if let last = joined.last, range.lowerBound - last.upperBound < gap {
            joined[joined.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
        } else {
            joined.append(range)
        }
    }
    return chunks(of: joined, seconds: longest)
}

/// Which phrases are really mine, from how well each one matches my voice. A phrase too short to check has no match,
/// and goes with the checked one closest in time.
/// On 79 public people, 0.35 loses 0 to 3% of my own phrases and lets through 1 to 2% of other people's.
public func pickMine(_ phrases: [(range: Range<Int>, match: Float?)], atLeast bar: Float = 0.35) -> [Bool] {
    let checked = phrases.filter { $0.match != nil }
    return phrases.map { phrase in
        func distance(_ other: Range<Int>) -> Int {
            max(0, other.lowerBound - phrase.range.upperBound, phrase.range.lowerBound - other.upperBound)
        }
        let match = phrase.match ?? checked.min { distance($0.range) < distance($1.range) }?.match
        return match.map { $0 >= bar } ?? true
    }
}
