#!/bin/sh
set -eu

PACKAGE_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BEGIN_MARKER='<!-- WHOLE-TASK-CONTROL BEGIN (Codex root only) -->'
END_MARKER='<!-- WHOLE-TASK-CONTROL END -->'
TEST_ROOT=${TMPDIR:-/tmp}/wtc-native-$$

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

cleanup() {
  rm -rf "$TEST_ROOT"
}
trap cleanup 0 1 2 15
mkdir -p "$TEST_ROOT/clean"

CODEX_HOME="$TEST_ROOT/clean" sh "$PACKAGE_DIR/install.sh" >/dev/null
[ ! -e "$TEST_ROOT/clean/AGENTS.md" ] || fail 'clean native install created AGENTS.md'
[ -f "$TEST_ROOT/clean/skills/whole-task-control/SKILL.md" ] || fail 'clean native install did not install the skill'

mkdir -p "$TEST_ROOT/coexist"
printf '%s\n' 'EXISTING-RULE' > "$TEST_ROOT/coexist/AGENTS.md"
cp "$TEST_ROOT/coexist/AGENTS.md" "$TEST_ROOT/coexist.before"
CODEX_HOME="$TEST_ROOT/coexist" sh "$PACKAGE_DIR/install.sh" >/dev/null
cmp "$TEST_ROOT/coexist.before" "$TEST_ROOT/coexist/AGENTS.md" >/dev/null || fail 'native install changed unrelated AGENTS.md'

mkdir -p "$TEST_ROOT/legacy"
printf '%s\n' 'BEFORE' "$BEGIN_MARKER" 'OLD-V2-RULE' "$END_MARKER" 'AFTER' > "$TEST_ROOT/legacy/AGENTS.md"
CODEX_HOME="$TEST_ROOT/legacy" sh "$PACKAGE_DIR/install.sh" >/dev/null
grep -Fq 'BEFORE' "$TEST_ROOT/legacy/AGENTS.md" || fail 'legacy migration removed content before the rule'
grep -Fq 'AFTER' "$TEST_ROOT/legacy/AGENTS.md" || fail 'legacy migration removed content after the rule'
if grep -Fq "$BEGIN_MARKER" "$TEST_ROOT/legacy/AGENTS.md" || grep -Fq 'OLD-V2-RULE' "$TEST_ROOT/legacy/AGENTS.md"; then
  fail 'native install left the legacy global rule in AGENTS.md'
fi

echo 'ALL_NATIVE_INSTALL_TESTS_PASSED'
