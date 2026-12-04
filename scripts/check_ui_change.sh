#!/usr/bin/env bash
# Pre-PR gate for front-end (UI) changes. See docs/ui-contract.md.
# Usage (from repo root): scripts/check_ui_change.sh [BASE_REF] [--ui-tests] [--allow PATH]...
#   BASE_REF     ref to diff against, default origin/main
#   --ui-tests   also run the XCUITest suite (about 13 minutes)
#   --allow PATH extra path allowed in check (a); for maintainers adding scaffolding, not for UI PRs
set -euo pipefail

BASE="origin/main"
RUN_UI_TESTS=0
EXTRA_ALLOW=()
while [ $# -gt 0 ]; do
  case "$1" in
    --ui-tests) RUN_UI_TESTS=1 ;;
    --allow) shift; EXTRA_ALLOW+=("${1:?--allow needs a path}") ;;
    -*) echo "unknown flag: $1" >&2; exit 2 ;;
    *) BASE="$1" ;;
  esac
  shift
done

cd "$(git rev-parse --show-toplevel)"
APP_DIR="apps/plutocracy"
SRC_DIR="$APP_DIR/Plutocracy"
PROJ="$APP_DIR/Plutocracy.xcodeproj"
CONTRACT="docs/ui-contract.md"
DEST="platform=iOS Simulator,name=iPhone 17"
LOG_DIR="$(mktemp -d)"

SUMMARY=()
FAILED=0
pass() { SUMMARY+=("PASS  $1"); }
fail() { SUMMARY+=("FAIL  $1"); FAILED=1; }
skip() { SUMMARY+=("SKIP  $1"); }

# (a) scope: only the app folder and the contract may change.
check_scope() {
  local label="(a) changes limited to $APP_DIR/ and $CONTRACT"
  if ! git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null; then
    echo "base ref '$BASE' not found" >&2; fail "$label (base ref missing)"; return
  fi
  local changed offenders=""
  changed="$( { git diff --name-only "$BASE"...HEAD; git diff --name-only HEAD; \
                git ls-files --others --exclude-standard; } | sort -u )"
  local f ok a
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    ok=0
    case "$f" in "$APP_DIR"/*|"$CONTRACT") ok=1 ;; esac
    for a in ${EXTRA_ALLOW[@]+"${EXTRA_ALLOW[@]}"}; do [ "$f" = "$a" ] && ok=1; done
    [ $ok -eq 0 ] && offenders+="$f"$'\n'
  done <<< "$changed"
  if [ -n "$offenders" ]; then
    echo "Files outside the allowed scope:"; printf '  %s\n' $offenders
    fail "$label"
  else pass "$label"; fi
}

# (b) the UI must not reach the engine.
check_engine_isolation() {
  local label="(b) no MVEEngine import or GameSession in $SRC_DIR"
  local hits
  hits="$(grep -rnE 'import[[:space:]]+MVEEngine|GameSession' --include='*.swift' "$SRC_DIR" || true)"
  if [ -n "$hits" ]; then echo "$hits"; fail "$label"; else pass "$label"; fi
}

# (c) narrowed float rule: Double/Float/CGFloat only in Theme.swift or on lines marked // layout or // visual.
check_float_rule() {
  local label="(c) Double/Float/CGFloat only in Theme.swift or on // layout, // visual lines"
  local hits
  hits="$(find "$SRC_DIR" -name '*.swift' ! -name 'Theme.swift' -print0 | xargs -0 awk '
    /\/\/ *(layout|visual)/ { next }
    { if ($0 ~ /(^|[^A-Za-z0-9_])(Double|Float|CGFloat)([^A-Za-z0-9_]|$)/) print FILENAME ":" FNR ": " $0 }
  ' || true)"
  if [ -n "$hits" ]; then echo "$hits"; fail "$label"; else pass "$label"; fi
}

# (d) every accessibility identifier in the contract table is still in the app sources.
check_identifiers() {
  local label="(d) contract accessibility identifiers present in $SRC_DIR"
  if [ ! -f "$CONTRACT" ]; then echo "$CONTRACT missing"; fail "$label"; return; fi
  local ids missing="" id needle count=0
  ids="$(awk '/<!-- ids:begin -->/{on=1;next} /<!-- ids:end -->/{on=0} on && /^\| *`/ {
              s=$0; sub(/^\| *`/,"",s); sub(/`.*/,"",s); print s }' "$CONTRACT")"
  while IFS= read -r id; do
    [ -z "$id" ] && continue
    count=$((count+1))
    case "$id" in
      *'<'*) needle="\"${id%%<*}" ;;   # dynamic id: match the literal prefix, e.g. "row.
      *) needle="\"$id\"" ;;
    esac
    grep -rqF --include='*.swift' -- "$needle" "$SRC_DIR" || missing+="$id"$'\n'
  done <<< "$ids"
  if [ "$count" -eq 0 ]; then echo "no identifiers found between ids:begin/ids:end markers"; fail "$label"
  elif [ -n "$missing" ]; then echo "Missing identifiers:"; printf '  %s\n' $missing; fail "$label"
  else pass "$label ($count checked)"; fi
}

# (e) xcodegen regeneration must be a no-op (the committed project is in step with project.yml and sources).
check_xcodegen() {
  local label="(e) xcodegen generate leaves $PROJ unchanged"
  if ! command -v xcodegen >/dev/null 2>&1; then
    echo "xcodegen not installed; skipping"; skip "$label (xcodegen missing)"; return
  fi
  local before after
  before="$(find "$PROJ" -type f -print0 | sort -z | xargs -0 shasum | shasum)"
  if ! (cd "$APP_DIR" && xcodegen generate >"$LOG_DIR/xcodegen.log" 2>&1); then
    tail -20 "$LOG_DIR/xcodegen.log"; fail "$label (xcodegen failed)"; return
  fi
  after="$(find "$PROJ" -type f -print0 | sort -z | xargs -0 shasum | shasum)"
  if [ "$before" != "$after" ]; then
    git --no-pager diff --stat -- "$PROJ" || true
    echo "The project was stale and has been regenerated; commit $PROJ with your change."
    fail "$label"
  else pass "$label"; fi
}

# (f) Debug build for the simulator.
check_build() {
  local label="(f) xcodebuild Debug simulator build (iPhone 17)"
  if xcodebuild -project "$PROJ" -scheme Plutocracy -configuration Debug -destination "$DEST" \
       CODE_SIGNING_ALLOWED=NO build >"$LOG_DIR/build.log" 2>&1; then
    local w; w="$(grep -c 'warning:' "$LOG_DIR/build.log" || true)"
    pass "$label (warnings: $w)"
    if [ "$w" != "0" ]; then grep 'warning:' "$LOG_DIR/build.log" | sort -u | head -20; fi
  else
    grep -E 'error:' "$LOG_DIR/build.log" | sort -u | head -20; tail -15 "$LOG_DIR/build.log"
    fail "$label (log: $LOG_DIR/build.log)"
  fi
}

# (g) UI tests, optional.
check_ui_tests() {
  if [ $RUN_UI_TESTS -eq 0 ]; then
    skip "(g) UI tests not run; run with --ui-tests (about 13 minutes) before merging a UI PR"
    return
  fi
  local label="(g) xcodebuild test (UI tests)"
  if xcodebuild -project "$PROJ" -scheme Plutocracy -configuration Debug -destination "$DEST" \
       CODE_SIGNING_ALLOWED=NO test >"$LOG_DIR/uitests.log" 2>&1; then
    pass "$label"
  else
    grep -E 'error:|failed' "$LOG_DIR/uitests.log" | sort -u | head -20
    fail "$label (log: $LOG_DIR/uitests.log)"
  fi
}

check_scope
check_engine_isolation
check_float_rule
check_identifiers
check_xcodegen
check_build
check_ui_tests

echo
echo "==== check_ui_change summary (base: $BASE) ===="
printf '%s\n' "${SUMMARY[@]}"
if [ $FAILED -ne 0 ]; then echo "RESULT: FAILED"; exit 1; fi
echo "RESULT: OK"
