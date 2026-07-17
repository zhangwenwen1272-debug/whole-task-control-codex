# Contributing to Whole Task Control

Thank you for improving Whole Task Control. Contributions should keep the Skill focused, evidence-based, and safe to install.

## Ways to contribute

- Report a reproducible installation, migration, restore, or behavior problem.
- Add a black-box behavior case that represents a general failure mode.
- Improve cross-platform tests, documentation, or accessibility of the instructions.
- Propose a smaller or clearer recovery contract without adding a second source of truth.

Use the behavior report template for task-drift examples and the bug template for installer or tooling defects. Report security issues through GitHub private vulnerability reporting, not a public issue.

## Development setup

You do not need to install the Skill into your real Codex configuration. The lifecycle tests create isolated temporary `CODEX_HOME` directories and remove them when finished.

Windows PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\test_install.ps1
```

macOS, Linux, or Git Bash:

```sh
sh tests/test_install.sh
```

Structure and evaluation-corpus validation:

```sh
python tests/validate_skill.py
python tests/validate_evals.py
```

For behavior changes, follow [the evaluation runbook](tests/evals/README.md). Keep raw baseline and treatment transcripts private when they contain project data; publish only sanitized evidence.

## Design rules

- Keep trigger conditions in the `SKILL.md` description. Do not add a global trigger rule.
- Recover only from surviving evidence and expose material unknowns.
- Keep discussion separate from authorization to mutate files.
- Treat examples as regression evidence, not hard-coded rules.
- Keep the Skill body concise. Put repository tests and contributor documentation outside the Skill directory.
- Preserve Windows PowerShell UTF-8 BOM encoding and POSIX LF line endings.

## Pull requests

Open a focused pull request from a topic branch. Include:

- the problem and affected owner layer;
- the behavior or installer contract that changed;
- the regression test or evaluation case;
- commands run and exact results;
- remaining behavior, platform, or release risk.

Do not include secrets, private prompts, private repository content, generated archives, or unrelated formatting changes.

## Release policy

A stable release requires passing Windows, Ubuntu, and macOS CI, Skill and evaluation-corpus validation, release archive checksum generation, and recorded behavior evaluation. A release candidate may be published earlier when its remaining evidence gaps are stated clearly.
