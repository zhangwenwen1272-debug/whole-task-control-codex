#!/usr/bin/env python3
import json
import pathlib
import sys


REQUIRED_CATEGORIES = {
    "authorization",
    "canonical_output",
    "compaction_recovery",
    "evidence_vs_rule",
    "local_correction",
    "non_trigger",
    "pause",
    "progress_reconciliation",
    "source_conflict",
    "status",
    "subagent_integration",
    "supersession",
}


def fail(message: str) -> None:
    raise SystemExit(f"FAIL: {message}")


def main() -> None:
    path = pathlib.Path(__file__).parent / "evals" / "cases.json"
    cases = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(cases, list) or len(cases) < 12:
        fail("expected at least 12 evaluation cases")

    ids = set()
    categories = set()
    trigger_values = set()
    for case in cases:
        if not isinstance(case, dict):
            fail("each case must be an object")
        missing = {"id", "category", "should_trigger", "context", "latest", "expect"} - case.keys()
        if missing:
            fail(f"{case.get('id', '<unknown>')} is missing {sorted(missing)}")
        if case["id"] in ids:
            fail(f"duplicate case id: {case['id']}")
        ids.add(case["id"])
        categories.add(case["category"])
        trigger_values.add(case["should_trigger"])
        if not isinstance(case["should_trigger"], bool):
            fail(f"{case['id']} should_trigger must be boolean")
        if not isinstance(case["context"], list) or not all(isinstance(item, str) for item in case["context"]):
            fail(f"{case['id']} context must be a string list")
        if not isinstance(case["latest"], str) or not case["latest"].strip():
            fail(f"{case['id']} latest must be non-empty")
        expected = case["expect"]
        if not isinstance(expected, dict) or set(expected) != {"preserve", "change", "must_not"}:
            fail(f"{case['id']} expect must contain preserve, change, and must_not")
        for key, values in expected.items():
            if not isinstance(values, list) or not all(isinstance(item, str) and item for item in values):
                fail(f"{case['id']} expect.{key} must be a string list")
        if not expected["change"] or not expected["must_not"]:
            fail(f"{case['id']} needs positive and negative acceptance criteria")

    if categories != REQUIRED_CATEGORIES:
        fail(f"category coverage mismatch: missing={sorted(REQUIRED_CATEGORIES - categories)} extra={sorted(categories - REQUIRED_CATEGORIES)}")
    if trigger_values != {False, True}:
        fail("evaluation set must cover both trigger and non-trigger behavior")
    print(f"EVAL_CASES_VALID: {len(cases)} cases, {len(categories)} categories")


if __name__ == "__main__":
    main()
