"""Integer-only arithmetic helpers (spec v2 section 5). The only module allowed to use //."""

INT64_MIN = -(2 ** 63)
INT64_MAX = 2 ** 63 - 1


def i64(x):
    """Assert x fits a signed 64-bit integer and return it."""
    assert INT64_MIN <= x <= INT64_MAX, "int64 overflow: %d" % x
    return x


def tdiv(a, b):
    """Integer division truncating toward zero (Swift /). Operands and product must fit int64."""
    i64(a)
    i64(b)
    assert b != 0, "division by zero"
    q = abs(a) // abs(b)
    return -q if (a < 0) != (b < 0) else q


def mul(a, b):
    """Guarded product."""
    return i64(i64(a) * i64(b))


def bp(x, r):
    """bp(x, r) = tdiv(x * r, 10000); the product is computed first and guarded."""
    return tdiv(mul(x, r), 10000)


def isqrt(n):
    """Floor integer square root by binary search."""
    assert n >= 0, "isqrt of negative"
    lo, hi = 0, 1
    while hi * hi <= n:
        hi *= 2
    while lo < hi - 1:
        mid = (lo + hi) // 2
        if mid * mid <= n:
            lo = mid
        else:
            hi = mid
    return lo


def clamp(x, lo, hi):
    assert lo <= hi
    return lo if x < lo else hi if x > hi else x
