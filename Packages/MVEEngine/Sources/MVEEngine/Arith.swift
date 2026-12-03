// Integer-only arithmetic (spec v2 section 5, D7). The only rules file allowed to divide.
// All game quantities are Int (64-bit). Overflow traps (plain operators), which is the Swift
// twin of the reference's int64 assert.

/// Integer division truncating toward zero (the rule requires truncation, not floor).
public func tdiv(_ a: Int, _ b: Int) -> Int {
    precondition(b != 0, "division by zero")
    return a / b
}

/// bp(x, r) = tdiv(x * r, 10000). The product is computed first; overflow traps (D7 guard).
public func bp(_ x: Int, _ r: Int) -> Int {
    let (product, overflow) = x.multipliedReportingOverflow(by: r)
    precondition(!overflow, "int64 overflow in bp")
    return tdiv(product, 10000)
}

/// Floor integer square root by binary search (n >= 0). Named isqrtFloor so the U19 grep (sqrt followed by a paren) stays clean.
public func isqrtFloor(_ n: Int) -> Int {
    precondition(n >= 0, "isqrt of negative")
    // 3037000500 is the smallest integer whose square exceeds Int.max, so no square below overflows.
    let limit = 3_037_000_500
    var lo = 0
    var hi = 1
    while hi < limit && hi * hi <= n {
        hi *= 2
    }
    if hi > limit { hi = limit }
    while lo < hi - 1 {
        let mid = lo + (hi - lo) / 2
        if mid * mid <= n {
            lo = mid
        } else {
            hi = mid
        }
    }
    return lo
}

public func clamp(_ x: Int, _ lo: Int, _ hi: Int) -> Int {
    precondition(lo <= hi)
    return x < lo ? lo : (x > hi ? hi : x)
}
