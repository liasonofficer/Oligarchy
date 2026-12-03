// SplitMix64 exactly as spec v2 section 5. The only file allowed wrapping operators and unsigned %.

public struct SplitMix64: Sendable, Equatable {
    public var state: UInt64

    public init(state: UInt64 = 0) {
        self.state = state
    }

    public mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Unbiased draw in 0..<n by rejection: t = 2^64 mod n.
    public mutating func bounded(_ n: UInt64) -> UInt64 {
        precondition(n > 0)
        let t = (0 &- n) % n
        while true {
            let x = next()
            if x >= t { return x % n }
        }
    }
}

/// Fisher-Yates over 12 cards, i = 11 down to 1, j = bounded(i + 1). Exactly 11 draws.
public func shuffle12(_ rng: inout SplitMix64, deck: [Int]? = nil) -> [Int] {
    var d = deck ?? Array(1...12)
    precondition(d.count == 12)
    var i = 11
    while i >= 1 {
        let j = Int(rng.bounded(UInt64(i + 1)))
        d.swapAt(i, j)
        i -= 1
    }
    return d
}
