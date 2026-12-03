import json
import os

import pytest

from arith import tdiv, bp, isqrt, clamp
from rng import SplitMix64, shuffle12

HERE = os.path.dirname(os.path.abspath(__file__))
M64 = (1 << 64) - 1


def test_U1_tdiv_truncates_toward_zero():
    assert tdiv(-1307500, 10000) == -130
    assert -1307500 // 10000 == -131  # the floor trap the helper avoids
    assert tdiv(7, 2) == 3 and tdiv(-7, 2) == -3 and tdiv(7, -2) == -3 and tdiv(-7, -2) == 3
    assert tdiv(0, 5) == 0


def test_U1_bp_single_truncation():
    assert bp(100000, 2000) == 20000
    assert bp(-1307500, 1) == -130


def test_U1_int64_guard():
    with pytest.raises(AssertionError):
        tdiv(2 ** 63, 1)
    with pytest.raises(AssertionError):
        bp(2 ** 40, 2 ** 40)
    assert bp(2 ** 40, 2 ** 22) == tdiv(2 ** 62, 10000)


def test_U1_isqrt_and_clamp():
    for n in list(range(0, 2000)) + [10 ** 12, 10 ** 12 - 1, 2 ** 62]:
        r = isqrt(n)
        assert r * r <= n < (r + 1) * (r + 1)
    assert clamp(-5000, -3000, 6500) == -3000
    assert clamp(9000, -3000, 6500) == 6500
    assert clamp(10, -3000, 6500) == 10


def ref_stream(seed, n):
    """Independent re-derivation of SplitMix64 with plain Python ints (no shared code)."""
    s = seed
    out = []
    for _ in range(n):
        s = (s + 11400714819323198485) % (1 << 64)  # 0x9E3779B97F4A7C15
        z = s
        z = ((z ^ (z >> 30)) * 13787848793156543929) % (1 << 64)  # 0xBF58476D1CE4E5B9
        z = ((z ^ (z >> 27)) * 10723151780598845931) % (1 << 64)  # 0x94D049BB133111EB
        out.append(z ^ (z >> 31))
    return out


def test_U18_seed0_first_output():
    assert SplitMix64(0).next() == 0xE220A8397B1DCDAF
    assert ref_stream(0, 1)[0] == 0xE220A8397B1DCDAF


def test_U18_bounded_threshold():
    assert (2 ** 64) % 10000 == 1616
    assert ((2 ** 64) - 10000) % 10000 == 1616


def test_U18_bounded_matches_reference_with_large_n():
    # Large n makes the rejection threshold large, so the rejection branch is exercised.
    n = (1 << 63) + 12345
    t = ((1 << 64) - n) % n
    for seed in range(20):
        raw = ref_stream(seed, 60)
        expect = next(x for x in raw if x >= t) % n
        assert SplitMix64(seed).bounded(n) == expect


@pytest.mark.parametrize("seed", [0, 1, 2 ** 63])
def test_U18_fixture_first_1000(seed):
    with open(os.path.join(HERE, "fixtures", "splitmix64_first1000.json")) as f:
        fx = json.load(f)
    stored = [int(h, 16) for h in fx[str(seed)]]
    assert len(stored) == 1000
    g = SplitMix64(seed)
    assert [g.next() for _ in range(1000)] == stored
    assert ref_stream(seed, 1000) == stored


def test_U18_shuffle12_is_fisher_yates_with_11_draws():
    g = SplitMix64(1)
    deck = shuffle12(g)
    assert sorted(deck) == list(range(1, 13))
    ref = ref_stream(1, 200)
    d = list(range(1, 13))
    k = 0
    for i in range(11, 0, -1):
        n = i + 1
        t = ((1 << 64) - n) % n
        while ref[k] < t:
            k += 1
        j = ref[k] % n
        k += 1
        d[i], d[j] = d[j], d[i]
    assert deck == d
    assert g.state == (1 + k * 0x9E3779B97F4A7C15) & M64
    assert k >= 11
