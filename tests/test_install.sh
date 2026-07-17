#!/bin/sh
set -eu

PACKAGE_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BEGIN_MARKER='<!-- WHOLE-TASK-CONTROL BEGIN (Codex root only) -->'
END_MARKER='<!-- WHOLE-TASK-CONTROL END -->'
MANAGED_FILE='.managed-by-whole-task-control'

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_file() {
  [ -f "$1" ] || fail "missing file: $1"
}

assert_absent() {
  [ ! -e "$1" ] || fail "unexpected path: $1"
}

assert_contains() {
  grep -Fq "$2" "$1" || fail "$1 does not contain: $2"
}

assert_not_contains() {
  if grep -Fq "$2" "$1"; then
    fail "$1 unexpectedly contains: $2"
  fi
}

assert_utf8_bom() {
  if command -v od >/dev/null 2>&1; then
    bytes=$(od -An -tx1 -N3 "$1" | tr -d ' \n')
  elif [ "$HASH_TOOL" = 'python3' ] || [ "$HASH_TOOL" = 'python' ]; then
    python_file=$(python_path "$1")
    bytes=$($HASH_TOOL -c 'import pathlib, sys; print(pathlib.Path(sys.argv[1]).read_bytes()[:3].hex())' "$python_file")
  else
    fail 'od or Python is required for BOM assertions'
  fi
  [ "$bytes" = 'efbbbf' ] || fail "$1 is not UTF-8 BOM encoded"
}

python_path() {
  path=$1
  if native_dir=$(CDPATH= cd -- "$(dirname -- "$path")" && pwd -W 2>/dev/null); then
    printf '%s/%s\n' "$native_dir" "${path##*/}"
  else
    printf '%s\n' "$path"
  fi
}

expect_failure() {
  if "$@" >/dev/null 2>&1; then
    fail "command unexpectedly succeeded: $*"
  fi
}

if command -v shasum >/dev/null 2>&1; then
  HASH_TOOL='shasum'
elif command -v sha256sum >/dev/null 2>&1; then
  HASH_TOOL='sha256sum'
elif command -v python >/dev/null 2>&1; then
  HASH_TOOL='python'
elif command -v python3 >/dev/null 2>&1; then
  HASH_TOOL='python3'
else
  fail 'no SHA-256 tool is available (shasum, sha256sum, or Python)'
fi

hash_file() {
  if [ "$HASH_TOOL" = 'shasum' ]; then
    output=$(shasum -a 256 "$1")
  elif [ "$HASH_TOOL" = 'sha256sum' ]; then
    output=$(sha256sum "$1")
  else
    python_file=$(python_path "$1")
    output=$($HASH_TOOL -c 'import hashlib, pathlib, sys; print(hashlib.sha256(pathlib.Path(sys.argv[1]).read_bytes()).hexdigest())' "$python_file")
  fi
  value=${output%% *}
  [ "${#value}" -eq 64 ] || fail "invalid SHA-256 output for $1"
  printf '%s\n' "$value"
}

TEST_ROOT=${TMPDIR:-/tmp}/wtc300-$$
cleanup() {
  rm -rf "$TEST_ROOT"
}
trap cleanup 0 1 2 15
mkdir -p "$TEST_ROOT"

for file in install.ps1 uninstall.ps1 restore.ps1 lib.ps1; do
  assert_utf8_bom "$PACKAGE_DIR/$file"
done

CLEAN="$TEST_ROOT/clean"
mkdir -p "$CLEAN"
CODEX_HOME="$CLEAN" sh "$PACKAGE_DIR/install.sh" >/dev/null
assert_file "$CLEAN/skills/whole-task-control/SKILL.md"
assert_file "$CLEAN/skills/whole-task-control/agents/openai.yaml"
assert_contains "$CLEAN/skills/whole-task-control/$MANAGED_FILE" '3.0.0-rc.1'
assert_absent "$CLEAN/AGENTS.md"
FIRST_HASH=$(hash_file "$CLEAN/skills/whole-task-control/SKILL.md")
CODEX_HOME="$CLEAN" sh "$PACKAGE_DIR/install.sh" >/dev/null
[ "$FIRST_HASH" = "$(hash_file "$CLEAN/skills/whole-task-control/SKILL.md")" ] || fail 'repeat install changed SKILL.md'
assert_absent "$CLEAN/AGENTS.md"

COEXIST="$TEST_ROOT/coexist"
mkdir -p "$COEXIST"
printf '%s\n' 'EXISTING-RULE' > "$COEXIST/AGENTS.md"
COEXIST_HASH=$(hash_file "$COEXIST/AGENTS.md")
CODEX_HOME="$COEXIST" sh "$PACKAGE_DIR/install.sh" >/dev/null
[ "$COEXIST_HASH" = "$(hash_file "$COEXIST/AGENTS.md")" ] || fail 'install changed unrelated AGENTS.md'
printf '%s\n' 'LATER-RULE' >> "$COEXIST/AGENTS.md"
CODEX_HOME="$COEXIST" sh "$PACKAGE_DIR/restore.sh" >/dev/null
assert_contains "$COEXIST/AGENTS.md" 'EXISTING-RULE'
assert_contains "$COEXIST/AGENTS.md" 'LATER-RULE'
assert_absent "$COEXIST/skills/whole-task-control"

REVERSED="$TEST_ROOT/reversed"
mkdir -p "$REVERSED"
printf '%s\n' 'KEEP' "$END_MARKER" 'MIDDLE' "$BEGIN_MARKER" 'AFTER' > "$REVERSED/AGENTS.md"
REVERSED_HASH=$(hash_file "$REVERSED/AGENTS.md")
expect_failure env CODEX_HOME="$REVERSED" sh "$PACKAGE_DIR/install.sh"
[ "$REVERSED_HASH" = "$(hash_file "$REVERSED/AGENTS.md")" ] || fail 'reversed marker failure mutated AGENTS.md'
assert_absent "$REVERSED/skills/whole-task-control"

CUSTOM="$TEST_ROOT/custom"
mkdir -p "$CUSTOM/skills/whole-task-control"
printf '%s\n' 'CUSTOM-SKILL' > "$CUSTOM/skills/whole-task-control/SKILL.md"
printf '%s\n' 'CUSTOM-AGENTS' > "$CUSTOM/AGENTS.md"
expect_failure env CODEX_HOME="$CUSTOM" sh "$PACKAGE_DIR/install.sh"
assert_contains "$CUSTOM/skills/whole-task-control/SKILL.md" 'CUSTOM-SKILL'
CODEX_HOME="$CUSTOM" sh "$PACKAGE_DIR/install.sh" --replace >/dev/null
CUSTOM_BACKUP=$(sed -n '1p' "$CUSTOM/whole-task-control-last-backup")
assert_contains "$CUSTOM_BACKUP/whole-task-control-original/SKILL.md" 'CUSTOM-SKILL'
assert_contains "$CUSTOM_BACKUP/agents-managed" '0'

LEGACY="$TEST_ROOT/legacy"
mkdir -p "$LEGACY/skills/whole-task-control"
printf '%s\n' 'OLD-V2-SKILL' > "$LEGACY/skills/whole-task-control/SKILL.md"
printf '%s\n' '2.1.1' > "$LEGACY/skills/whole-task-control/$MANAGED_FILE"
printf '%s\n' 'BEFORE' "$BEGIN_MARKER" 'OLD-V2-RULE' "$END_MARKER" 'AFTER' > "$LEGACY/AGENTS.md"
LEGACY_HASH=$(hash_file "$LEGACY/AGENTS.md")
CODEX_HOME="$LEGACY" sh "$PACKAGE_DIR/install.sh" >/dev/null
assert_contains "$LEGACY/AGENTS.md" 'BEFORE'
assert_contains "$LEGACY/AGENTS.md" 'AFTER'
assert_not_contains "$LEGACY/AGENTS.md" "$BEGIN_MARKER"
LEGACY_BACKUP=$(sed -n '1p' "$LEGACY/whole-task-control-last-backup")
assert_contains "$LEGACY_BACKUP/agents-managed" '1'
CODEX_HOME="$LEGACY" sh "$PACKAGE_DIR/restore.sh" >/dev/null
[ "$LEGACY_HASH" = "$(hash_file "$LEGACY/AGENTS.md")" ] || fail 'legacy restore did not restore exact AGENTS.md'
assert_contains "$LEGACY/skills/whole-task-control/SKILL.md" 'OLD-V2-SKILL'

DRY="$TEST_ROOT/dry"
mkdir -p "$DRY"
printf '%s\n' 'DRY-KEEP' > "$DRY/AGENTS.md"
DRY_HASH=$(hash_file "$DRY/AGENTS.md")
CODEX_HOME="$DRY" sh "$PACKAGE_DIR/install.sh" --dry-run >/dev/null
[ "$DRY_HASH" = "$(hash_file "$DRY/AGENTS.md")" ] || fail 'dry run mutated AGENTS.md'
assert_absent "$DRY/skills/whole-task-control"
assert_absent "$DRY/backups"

UNINSTALL="$TEST_ROOT/uninstall"
mkdir -p "$UNINSTALL"
printf '%s\n' 'ORIGINAL-RULE' > "$UNINSTALL/AGENTS.md"
CODEX_HOME="$UNINSTALL" sh "$PACKAGE_DIR/install.sh" >/dev/null
printf '%s\n' 'LATER-RULE' >> "$UNINSTALL/AGENTS.md"
CODEX_HOME="$UNINSTALL" sh "$PACKAGE_DIR/uninstall.sh" >/dev/null
assert_contains "$UNINSTALL/AGENTS.md" 'ORIGINAL-RULE'
assert_contains "$UNINSTALL/AGENTS.md" 'LATER-RULE'
assert_absent "$UNINSTALL/skills/whole-task-control"
CODEX_HOME="$UNINSTALL" sh "$PACKAGE_DIR/restore.sh" >/dev/null
assert_contains "$UNINSTALL/AGENTS.md" 'LATER-RULE'
assert_file "$UNINSTALL/skills/whole-task-control/SKILL.md"

EMPTY_UNINSTALL="$TEST_ROOT/empty-uninstall"
mkdir -p "$EMPTY_UNINSTALL"
CODEX_HOME="$EMPTY_UNINSTALL" sh "$PACKAGE_DIR/uninstall.sh" >/dev/null
assert_absent "$EMPTY_UNINSTALL/backups"
assert_absent "$EMPTY_UNINSTALL/whole-task-control-last-backup"

OUTSIDE="$TEST_ROOT/outside"
OUTSIDE_TARGET="$TEST_ROOT/outside-target"
mkdir -p "$OUTSIDE" "$OUTSIDE_TARGET"
printf '%s\n' "$OUTSIDE_TARGET" > "$OUTSIDE/whole-task-control-last-backup"
expect_failure env CODEX_HOME="$OUTSIDE" sh "$PACKAGE_DIR/restore.sh"

sh "$PACKAGE_DIR/tests/test_native_install.sh" >/dev/null
assert_contains "$PACKAGE_DIR/whole-task-control/SKILL.md" 'Recover only from evidence that still exists'
assert_contains "$PACKAGE_DIR/whole-task-control/SKILL.md" 'Progress precedence'
assert_contains "$PACKAGE_DIR/whole-task-control/agents/openai.yaml" 'allow_implicit_invocation: true'
assert_absent "$PACKAGE_DIR/global-rule.txt"

POWERSHELL_OUTPUT=''
if command -v pwsh >/dev/null 2>&1; then
  POWERSHELL_OUTPUT=$(pwsh -NoProfile -File "$PACKAGE_DIR/tests/test_install.ps1") || fail 'native PowerShell tests failed under pwsh'
elif command -v powershell.exe >/dev/null 2>&1; then
  POWERSHELL_TEST_PATH="$PACKAGE_DIR/tests/test_install.ps1"
  if command -v wslpath >/dev/null 2>&1; then
    POWERSHELL_TEST_PATH=$(wslpath -w "$POWERSHELL_TEST_PATH")
  fi
  POWERSHELL_OUTPUT=$(powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$POWERSHELL_TEST_PATH") || fail 'native PowerShell tests failed under powershell.exe'
else
  echo 'POWERSHELL_RUNTIME_NOT_FOUND: native PowerShell tests skipped'
fi
if [ -n "$POWERSHELL_OUTPUT" ]; then
  printf '%s\n' "$POWERSHELL_OUTPUT"
  case "$POWERSHELL_OUTPUT" in
    *ALL_V300_POWERSHELL_TESTS_PASSED*) ;;
    *) fail 'native PowerShell tests did not emit their final success marker' ;;
  esac
fi

echo "HASH_TOOL=$HASH_TOOL"
echo 'ALL_V300_SHELL_INSTALL_TESTS_PASSED'
