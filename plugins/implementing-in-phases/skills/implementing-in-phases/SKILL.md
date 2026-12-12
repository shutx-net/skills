---
name: implementing-in-phases
description: Splits an implementation task into phases, writes a JSON plan for each phase to a temporary directory, and implements the phases one at a time. Use for requests such as 「フェーズ分割で実装して」, 「計画を立ててから実装して」, or 「implで」, and for medium to large implementation or refactoring tasks with several steps that should proceed in a structured way.
---

# implementing-in-phases — Phased Implementation

A workflow that separates planning from implementation. Write a JSON plan for each phase to a temporary directory outside the git repository, validate its structure with a script, then implement one phase at a time.

## Rules

- Commit or push only when the user asks.
- If you find something that would change the task's scope, ask the user before implementing further. Implementers don't decide this themselves; they return to the parent.
- This workflow is too much only for a change that fits in one file and a few lines, tests included. In that case, say so, propose implementing it directly, and wait for the user's reply.
- For a larger task, when the user named this skill (including through its slash command) or asked for phases or a plan before implementing, follow the approach the user chose. Don't skip steps or ask again how to proceed because of the task's size. If the workflow seems like more than the task needs, say so briefly and follow the steps.

## When you can't ask the user

Even when you can't ask the user, such as in a headless run, the parent doesn't make the user's decisions (`openQuestions` and `needs_user_decision`) for them. An option the user didn't choose would get built into the implementation and tests, and would have to be redone if the user chose another.

- Stop. Before implementation, don't start it; during implementation, don't move on to the next phase. Report the remaining questions and the options offered, the results so far, and the plan directory.
- Only if the user asked you to proceed without asking, adopt an option and proceed: for `openQuestions`, the planner's recommendation; for `needs_user_decision`, the option with the smallest change that is easiest to undo. Leave failures that predate the task unfixed. Record each adopted option in the affected phases' `constraints`, marked as unconfirmed by the user, empty `openQuestions`, and validate again. List them in the completion report as well.

## Roles

| Role | Responsibilities |
| --- | --- |
| Parent (this conversation) | Validating and confirming the plan, checking each phase's result, talking with the user, the completion report |
| Planner | Investigation, design, and the phase split; each phase's effort; plan revisions; root-cause analysis; final review of important changes |
| Implementer | Implementation and tests for one phase |

- **With subagents**: launch the planner and the implementers (one per phase) as subagents. Don't change the parent's model.
- **Without a subagent mechanism, or when the user says not to use subagents**: take every role yourself, in order. Don't switch models, and don't read a host guide. Treat the plan's effort as a guide to how deeply to work, and say in the completion report that it couldn't be applied as a parameter.
- The user's explicit choices (model, effort, approach) and the host's enforced settings and limits take precedence. Don't report a setting as applied unless you confirmed it.
- Subagents' questions come back to the parent, and the parent asks the user.

## Launch settings by host

With subagents, read exactly **one** guide, the one for your host, before Step 0. It gives model names, launch arguments, and how to resume a subagent. When the user only wants to check launch settings, read the guide for the host the user named.

| Host | Guide |
| --- | --- |
| Claude Code | `LOAD references/claude-code.md` |
| Codex | `LOAD references/codex.md` |

On other hosts, follow the launch tool's specification, and don't use arguments it doesn't have. If you can choose models, use a reasoning-focused model for the planner and a regular coding model for implementers; otherwise, inherit the parent's model.

The role guides and the validation script are in these files. Copy them to the plan directory in Step 1, and give subagents their paths instead of pasting their contents.

| Contents | File |
| --- | --- |
| Planner's guide | `LOAD references/planner.md` |
| Implementer's guide | `LOAD references/implementer.md` |
| Format and checks for plan and result files | `LOAD references/plan-schema.md` |
| Validation script for plan and result files | `scripts/validate_plan.py` |

## Workflow

### Step 0: Choose effort levels

Check whether the user's prompt specifies an effort level. If it doesn't, don't ask.

- **Specified**: use that level for every role and phase. Read a mention of effort in the request, such as 「effort は high」, as a setting for every role in this workflow, not for the parent's conversation. Expressions of degree, such as 「軽く」 (lightly) or 「入念に」 (thoroughly), also count.
- **Not specified**: launch the planner at `high`. The planner chooses each implementer's effort per phase and writes it to `phase-NN.json` (criteria in `planner.md`). It's usually `medium` or `high`; `xhigh` and `max` are exceptions that need a reason.

Pass effort through the host's effort parameter every time you launch a subagent; writing it in the prompt doesn't set it. On a host without such a parameter, write it in the launch prompt. Replace a level the host or model doesn't accept with the nearest lower level it accepts, and say so in the completion report.

### Step 1: Prepare the plan directory

Put the plan JSON **outside the git repository**. Never create it inside the repository.

- Create the plan directory with `mkdir -p` under the environment's temporary working directory (such as a scratchpad) if there is one, otherwise under `/tmp` (for example `/tmp/implementing-in-phases/<YYYYMMDD-HHMMSS>/`). Note the absolute paths of the plan directory and the repository root (`repoRoot`).
- Copy `references/planner.md`, `references/implementer.md`, `references/plan-schema.md`, and `scripts/validate_plan.py` to the plan directory, and use those copies from then on. Copy them from `${CLAUDE_SKILL_DIR}` on Claude Code, and from the directory containing this SKILL.md on other hosts. This avoids reading outside the working directory and searching for the skill again later.
- If you can't write, for example in a read-only mode, tell the user and ask them to make writing possible.

### Step 2: Write the plan

The planner (one subagent, or you) writes the plan following `planner.md`. Use an agent type that can write files, so the planner can save the plan. Give it:

- The task: the user's full request or a faithful summary
- `repoRoot`, the plan directory, and the absolute paths of `planner.md` and `plan-schema.md` in the plan directory
- The effort level the planner itself runs at, which it records in `plan-index.json`
- The effort level the user specified. If there is none, tell it to choose one per phase, and give it the level names the host accepts

The planner doesn't change source code. In a git repository, the parent compares the output of `git status --porcelain` before and after planning to confirm that the working tree didn't change.

### Step 3: Validate and confirm the plan

1. Run the plan directory's copy of the validation script: `python3 <plan-directory>/validate_plan.py <plan-directory>` (it needs only the standard library).
   - If the copy is missing, copy it again from the Step 1 source. Don't search for the skill directory with `find` or similar, which can pick up an old version.
   - Have the planner fix each ERROR, or fix it yourself, and run the script again. Don't start implementing while any ERROR remains. Review each WARNING and fix it if needed.
   - If Python isn't available, check the items under Validation in `plan-schema.md` yourself, and say in the completion report that the script wasn't run.
2. If `openQuestions` remain, ask the user. Record each answer in the affected phases' `constraints`, and if an answer differs from the planner's recommendation, have the planner update those phases. Empty `openQuestions`, then validate again. Never empty it without an answer: the script can't tell answered questions from deleted ones. If you can't ask the user, follow "When you can't ask the user".
3. Show the user a short phase list (title, goal, dependencies, effort). Give the reason for any `xhigh` or `max` phase.
4. Before launching a `max` phase, ask the user, unless the user specified `max`. If the user declines or can't be asked, change that phase's `effort` to `xhigh`, validate again, and say so in the completion report.
5. Fix obvious problems in the plan, such as drifting from the task or splitting it too finely, before going on.

### Step 4: Implement each phase

Work through the phases in `dependsOn` order, repeating these steps for each phase.

1. **Delegate to an implementer** (one per phase, or yourself without subagents). Have it follow `implementer.md`, and launch it at the `effort` in its `phase-NN.json`. Don't paste plan or result contents. Give it the absolute paths of `implementer.md`, `plan-schema.md`, `plan-index.json`, its `phase-NN.json`, and the `result-NN.json` of each phase it depends on, all in the plan directory, plus the path of the `result-NN.json` to write.
2. **Check the result.**
   - If the implementer returned without `result-NN.json`, including when it ended with a question, don't redo the phase; resume the same implementer. Answer its questions from the plan, and ask the user only what needs the user's decision.
   - Run the plan directory's validation script again, and check the format of `result-NN.json` too.
   - Compare the report with the actual changes (`git status`, `git diff`, and so on), and look for changes the report doesn't mention or the plan doesn't include.
3. **Act on `status`.**
   - `completed`: go on to the next phase.
   - `unverified`: check whether the parent can run the verification that wasn't run. If not, tell the user and decide whether to go on.
   - `needs_replan`: have the planner assess the impact and update the affected phases, validate again, then go on.
   - `needs_user_decision`: ask the user. If the only reason is a failure that predates the task, ask whether to fix it or leave it and go on. To fix it, have the planner update the plan and validate again. To leave it, record that decision in the remaining phases' `constraints`, validate again, and go on. Don't rewrite `verification`, and don't treat the known failure as passing. When a later phase returns for the same reason, confirm that it's the failure you recorded, and go on without asking again. If you can't ask the user, follow "When you can't ask the user".
   - `blocked`: isolate the missing tools, services, or permission errors. Don't try to solve it only by switching models.
   - `failed`: give the planner the diff, the reproduction steps, the failure logs, and what was tried, and have it find the cause. Update the plan if needed, validate again, and redo the phase. If the planner changed the phase's effort, launch a new implementer at that level.

Phases that don't depend on each other may run in parallel only when they change different files (the validation script warns about overlaps). Don't run them in parallel when their verification commands share build output, a database, ports, or the like.

### Step 5: Verify everything and report

- After every phase is done, run the project's full checks, such as tests and lint.
- Have the planner's model review important changes as needed, such as changes to a public API, data migrations, or security. For a security change that needs a deeper review, you may hand it to a new agent at `max` after asking the user.
- Include in the completion report:
  - The phases implemented and an overview of the changed files
  - Verification results, keeping verification that wasn't run and pre-existing failures the user chose to leave apart from successes
  - Deviations from the plan, and options adopted without the user's confirmation
  - The model and effort requested for each role (per phase for implementers), and which of them you confirmed were applied
  - The plan directory
