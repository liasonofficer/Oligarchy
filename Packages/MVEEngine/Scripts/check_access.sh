#!/usr/bin/env bash
# V4 access check: typechecks snippets against the built MVEEngine module with a
# plain `import MVEEngine` (no @testable). Exit 0 only when every expectation holds.
set -u
PKG="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PKG" || exit 2
swift build >/dev/null 2>&1 || { echo "swift build failed"; exit 2; }
BIN="$(swift build --show-bin-path)"
MOD="$BIN/Modules"; [ -d "$MOD" ] || MOD="$BIN"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fail=0
check() { # name expect(ok|fail) body [error-regex required when expect=fail]
  local f="$TMP/$1.swift"
  printf 'import MVEEngine\nfunc probe(session: GameSession) {\n    let s = session.state\n    var m = s\n    _ = m\n    %s\n}\n' "$3" > "$f"
  if xcrun swiftc -typecheck -I "$MOD" "$f" >"$TMP/$1.log" 2>&1; then got=ok; else got=fail; fi
  if [ "$got" = fail ] && [ -n "${4:-}" ] && ! grep -Eq "$4" "$TMP/$1.log"; then echo "FAIL $1: failed for an unexpected reason"; cat "$TMP/$1.log"; fail=1
  elif [ "$got" = "$2" ]; then echo "PASS $1 ($2)"; else echo "FAIL $1: expected $2, got $got"; cat "$TMP/$1.log"; fail=1; fi
}
check set_cash       fail 'm.cash = 1' 'cannot assign|inaccessible|setter'
check init_state     fail 'let _ = GameState()' 'inaccessible|cannot be used|argument passed to call|no exact matches'
check reduce         fail 'let _ = reduce(s, .advance)' 'non-function type|cannot find .reduce.'
check read_deck      fail 'let _ = s.deck' 'inaccessible|no member .deck.'
check read_rng       fail 'let _ = s.rngState' 'inaccessible|no member .rngState.'
check read_cash      ok   'let _ = session.state.cash'
check legal_actions  ok   'let _ = legalActions(s)'
check save_decode    ok   'let _ = SaveCodec.decode("x")'
check apply_mutating fail 'var x = session; x.apply(.advance)' 'inaccessible|no member .apply.|cannot find|is internal'
check applying_ok    ok   'let _ = session.applying(.advance)'
check event_cost     fail 'let _ = eventCost(s, 1)' 'cannot find .eventCost.|inaccessible'
check event_options  fail 'let _ = eventOptions(s, 1)' 'cannot find .eventOptions.|inaccessible'
check save_header    fail 'let _: SaveHeader? = nil' 'cannot find type .SaveHeader.|inaccessible'
check clamp_hidden   fail 'let _ = clamp(1, 0, 2)' 'cannot find .clamp.|inaccessible'
exit $fail
