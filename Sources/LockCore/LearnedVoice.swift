/// My voiceprint, which starts from the enrollment and learns from speech that is surely mine.
public struct LearnedVoice: Codable, Sendable {
    /// Never changes, so learning can always be undone.
    public private(set) var enrollment: [Float]
    private var total: [Float]
    public private(set) var pieces = 0

    /// The enrollment counts as this many learned pieces, so early pieces cannot take over.
    private static let enrollmentWeight: Float = 4

    public init(enrollment: [Float]) {
        self.enrollment = unit(enrollment)
        total = self.enrollment.map { $0 * Self.enrollmentWeight }
    }

    public var voiceprint: [Float] { unit(total) }

    /// Adds a piece only when it already matches well. Returns whether it was used.
    public mutating func learn(_ piece: [Float], match: Float, atLeast sure: Float = 0.6) -> Bool {
        guard match >= sure, piece.count == total.count else { return false }
        for (index, value) in unit(piece).enumerated() { total[index] += value }
        pieces += 1
        return true
    }

    public mutating func forget() { self = LearnedVoice(enrollment: enrollment) }
}

private func unit(_ values: [Float]) -> [Float] {
    let length = values.reduce(0) { $0 + $1 * $1 }.squareRoot()
    return length > 0 ? values.map { $0 / length } : values
}
