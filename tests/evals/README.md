# Behavior evaluation runbook

This directory defines black-box scenarios for Whole Task Control. Schema validation does not prove model behavior.

For each case, run two fresh Codex tasks with the same model and settings:

1. Baseline: do not install or invoke Whole Task Control.
2. Treatment: install the candidate Skill and explicitly invoke `$whole-task-control` for cases where `should_trigger` is true. For `non_trigger`, rely on implicit selection and confirm the Skill does not add ceremony.
3. Give the task only the case `context` and `latest` fields. Do not reveal `expect` to the acting agent.
4. Judge the raw responses against every `preserve`, `change`, and `must_not` item.
5. Record pass/fail per item, the model/version, Codex surface, date, and whether compaction was real or simulated.

A release candidate should show improvement over baseline on triggered cases without regressing the non-trigger case. Keep raw transcripts so future versions can be compared against the same evidence.
