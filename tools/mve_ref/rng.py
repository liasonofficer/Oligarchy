"""SplitMix64 RNG exactly as spec v2 section 5."""

MASK = 0xFFFFFFFFFFFFFFFF
TWO64 = 2 ** 64


class SplitMix64:
    def __init__(self, state=0):
        self.state = state & MASK

    def next(self):
        self.state = (self.state + 0x9E3779B97F4A7C15) & MASK
        z = self.state
        z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
        z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
        return z ^ (z >> 31)

    def bounded(self, n):
        assert n > 0
        t = (TWO64 - n) % n
        while True:
            x = self.next()
            if x >= t:
                return x % n


def shuffle12(rng, deck=None):
    """Fisher-Yates over 12 cards, i = 11 down to 1, j = bounded(i + 1). Exactly 11 draws."""
    d = list(range(1, 13)) if deck is None else list(deck)
    assert len(d) == 12
    for i in range(11, 0, -1):
        j = rng.bounded(i + 1)
        d[i], d[j] = d[j], d[i]
    return d
