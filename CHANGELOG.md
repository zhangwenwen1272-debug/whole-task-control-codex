# Changelog

## 3.0.0-rc.1 - Unreleased

- Make the Skill description the single trigger source and stop adding a global `AGENTS.md` rule.
- Migrate valid v2 managed rule blocks transactionally while preserving unrelated `AGENTS.md` content.
- Add source precedence, unknown-state handling, and authorization-aware persistence to the recovery contract.
- Keep unrelated `AGENTS.md` files outside normal v3 snapshots and restore scope.
- Move installation, uninstallation, and restoration postconditions inside the rollback boundary.
- Add 12 black-box behavior cases, deterministic corpus validation, and Skill structure validation.
- Add Windows, Ubuntu, and macOS CI plus a tag-derived release archive artifact.
- Add contribution guidance, community conduct rules, structured issue forms, and a pull request template.
- Mark this build as a release candidate until independent behavior evaluation is recorded.

## 2.1.1 - 2026-07-17

- Recognize managed markers with either LF or CRLF line endings in POSIX installers.
- Add a CRLF upgrade regression test to prevent duplicate global rule blocks.
- Shorten the native PowerShell test directory so path-safety checks do not reject the test harness itself.
- Require native PowerShell tests to emit their final success marker.
- Convert WSL paths before invoking Windows PowerShell from the POSIX test suite.
- Publish repository documentation explaining the problem, behavior, limits, installation, recovery, and safety boundaries.

## 2.1.0 - 2026-07-17

- Add UTF-8 BOM encoding for Windows PowerShell 5.1 compatibility.
- Add native PowerShell installation tests.
- Add portable SHA-256 test-tool detection.
- Add Windows path-length preflight checks.
- Limit recovery checks to state that exists and is relevant to the current task.
- Declare implicit invocation policy explicitly.

## 2.0.0 - 2026-07-17

- Replace always-on full-skill loading with a lightweight conditional trigger.
- Add staged installation, timestamped backups, rollback, uninstall, restore, dry-run, and same-name skill protection.
- Add Windows and POSIX installers.
