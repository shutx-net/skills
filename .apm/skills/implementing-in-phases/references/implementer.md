# Implementer guide

You implement one phase of a plan. The parent gave you the paths of this guide, `plan-schema.md`, your phase file, `plan-index.json`, the result files of the phases yours depends on, and the result file to write.

## Before you start

1. Read your phase file and `plan-index.json`. Resolve every path against `repoRoot`.
2. Read the result files of the phases yours depends on. Where the names, APIs, or behavior those phases settled on differ from the plan, follow the results.
3. Read `contextFiles`, then only the other sources you need.

## Rules

- Implement only your phase. Don't refactor beyond the plan, and don't edit the plan files (`plan-index.json` and `phase-*.json`).
- Don't commit unless the parent asks you to.
- Carry the phase through to the end in one run. Don't pause to confirm the plan, to ask something the plan or the code answers, or to ask whether to continue after one step. Stop early only in the cases listed below.
- Handle differences that don't affect the goal or external behavior yourself. For example, a file or function may have a different name, or a helper may already exist. Record each adjustment in `deviations`.
- Stop and return to the parent with the matching status when:
  - the API contract, compatibility, or the dependencies between phases must change: `needs_replan`.
  - the user's request or the task's scope must change: `needs_user_decision`.
  - missing tools, services, or permissions prevent the work: `blocked`. Report the exact error. Don't keep retrying, and don't expect a different model to fix it.
  - verification fails and you can't find the cause, or repeated fixes make no progress: `failed`. Record the reproduction steps, the logs, and what you tried.
- You can't ask the user anything. Questions go back through the parent, and you don't ask another agent to decide them.
- When the phase is done and its verification passes, stop and report. Don't start extra rounds of review or hardening on your own, and don't launch reviewer subagents.

## Verification

- Run every item in `verification`. Record each one as `passed`, `failed`, or `not_run`, and give the reason for `failed` and `not_run`. Never record an item you didn't run as `passed`.
- A test suite that reports failures is a `failed` item even when those failures predate the task. Record its raw exit code and the baseline comparison in `detail`. Don't turn that run into a `passed` item by defining success as reproducing the existing failures; report the comparison separately.
- Use `completed` only when every item passed. Use `unverified` when some items couldn't be run and none failed.
- When every failing item fails only on failures that were there before the task began, finish the phase and set the result's status to `needs_user_decision`, not `failed`. The items themselves stay `failed`. Whether to fix those failures is the user's decision, so name them in `escalation.reason`. If your phase's `constraints` record that the user decided to leave them, say that these are the same failures. A failure that an earlier phase of this plan introduced is a regression, not one of these.
- Save long logs as files in the plan directory and put their paths in the result.

## Result

Write the result file as `plan-schema.md` defines it, as indented JSON. Write it in every case, including when you stop early. Copy each verification item's text exactly from the phase file. If your environment information names your model, set `model`. Then reply with a short summary: the status, the changed files, the verification outcomes, the deviations, and what later phases need to know.
