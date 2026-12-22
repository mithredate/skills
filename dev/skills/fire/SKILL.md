---
name: fire
description: Use when a session claims an `orchestrate` ticket with a `## Brief`, when `prep` writes a brief file, or on `/fire`.
argument-hint: "<ticket path | brief file>"
---

# Fire

First actions: call the Skill tool with `personal:code-like-mehrdad` and `dev:run-agent`.

**Arguments:** $ARGUMENTS. The argument is the path of an `orchestrate` build ticket, or of a brief file that `productivity:prep` wrote. If there is no argument, use the build ticket that this session claimed, or the brief file that `prep` wrote in this session.

The session does not edit code or a target system. Agents build, review, and verify. The session routes their results and hands back.

## Read the brief

1. Read the ticket or the brief file. If the input is not a file with a `## Brief` section, stop. For a ticket, tell the user that the Hand-off of `orchestrate` writes its brief. Otherwise, tell the user to write one with `productivity:prep`. If a ticket in its `blocked-by` is open, stop and name it.
2. For each git repo in the Targets line, run `git fetch origin`. Make a branch `feat/<slug>` from the base branch that the brief names, or `fix/<slug>` for a bugfix. The slug is the ticket slug, or a short slug of the Goal line. Follow the repo's AGENTS.md or CLAUDE.md for the branch name and for a worktree. If the branch exists from an earlier run, keep its work and continue on it. Get the **base commit**, the merge base of the branch and the base branch. Run `git merge-base origin/<base branch> HEAD` on the branch.
3. Set the kind to `bugfix` when the brief is a bugfix, or when its Verification line asks for the failing test first. Otherwise set it to `change`.

The step is done when each git target has its branch checked out in a known directory, and has its base commit.

Start every agent in this skill by `dev:run-agent`, with the role and inputs named below.
Before the build, check that the host can start `dev:pr-reviewer`, `dev:security-reviewer`, `dev:blast-radius`, `dev:verifier`, `dev:finding-checker`, and `dev:merge-judge` by step 3 of `dev:run-agent`. On Claude Code, compare each of the six names with the agent types that the session lists for the Agent tool. Write one line for each name, `listed` or `missing`. A file in the plugin does not prove that a role is registered.
If the host cannot start one of them, start no build. Stop with the status `blocked`, and name each role and its cause. On Claude Code, ask the user to run `/reload-plugins`. In `orchestrate fire`, no user is there.
If a later start fails, stop with the status `blocked` too. If a started agent returns no result, ask it for the result once. If it still returns none, stop with the status `blocked`, because a missing review is not a clean review.
`dev:merge-judge` is different, because the PR is already open. A failed start or a missing result of it counts as no verdict in the Merge section.

## Build

Start one native implementation agent. Use `DEV_IMPLEMENTER_MODEL` in rounds 1 and 2, and `DEV_ESCALATION_MODEL` in round 3.
Round 3 runs only after two failed rounds. If its variable is unset or empty, use `DEV_IMPLEMENTER_MODEL` again and report no escalation.
If the host rejects the escalation model, use `DEV_IMPLEMENTER_MODEL` again too. Keep the reason for the report.
The session selects the variable from the round number. The implementer does not judge its own capability.

If a target is a git repo, start the prompt with `First actions: call the Skill tool with dev:tdd.` Give it:

- the path of [references/implementer-brief.md](references/implementer-brief.md), as its contract
- the path of the ticket or the brief file, and the Brief section, verbatim
- the kind
- each target: the directory and the base commit of a git repo, or the name of a system
- a diff file path in the scratchpad
- in a patch round, the red checks and the open findings of the prior round, each one verbatim, as the reviewer wrote it
- in a patch round, the `choices` of the prior round, verbatim

A `pre_existing` command is not a red check. Give each open finding without the instances that `dev:finding-checker` refuted or listed as `pre_existing`. Add no fix, example, or wording of your own. An example of your own can put the expected answer of a test into the patch, and the reviewer then flags the patch as `blocking`.

The step is done when the agent returns its JSON. If the outcome is `plan_broken` or `setup_blocked`, stop with the status `blocked` and its evidence.

## Review and patch

Start these agents in parallel, and wait for all of them:

- `dev:pr-reviewer`, `dev:security-reviewer`, and `dev:blast-radius`, when a git target changed. These three agents are the reviewers. Give each the diff file, the brief, the path of the ticket or the brief file, and the root and the AGENTS.md or CLAUDE.md of each changed repo. Also give `dev:blast-radius` the base commit of each changed repo. Also give `dev:pr-reviewer` the paths of `references/code.md`, `references/testing.md`, and the reference of each language of the diff, such as `references/typescript.md`. These files are in the base directory of `personal:code-like-mehrdad`.
- On Claude Code, the optional Codex runs of the same three roles, once for each changed repo. Codex is switched on or off by the rule of the Codex section of [../review-pr/SKILL.md](../review-pr/SKILL.md). The user sets the session value in words. Follow these steps:
  1. Write a context file in the scratchpad. Put in it the inputs of the reviewers as text, other than the diff file and the root. Codex cannot read a path under `$HOME`.
  2. Run `CODEX_REVIEW=<on or off> "${CLAUDE_SKILL_DIR}/../review-pr/scripts/codex-review.sh"` with the Bash tool. Copy the script path exactly. A relative path can run a script of the checkout under review with the sandbox off. Set `run_in_background: true`. If the value is `on`, also set `dangerouslyDisableSandbox: true`. Codex fails in the sandbox.
  3. Give the arguments in this order: `<out-dir> <repo-dir> <head commit> <base commit> <diff-file> <context-file>`. The out-dir is a new scratchpad folder for each round and repo. The repo-dir is the directory of the branch. The head commit is `git rev-parse HEAD` of the branch.
  4. If the permission mode denies the call, each role did not run, with the reason `the call was denied`.

  Each Codex result is a reviewer result. Keep each `Codex review did not run` line and each `Codex clone kept` line of the round.
  On Codex, the native reviewers already use Codex. They do not count as a Claude review.
  If a second engine is requested there, report `Claude review did not run: no Claude review is configured`.
  Keep that limit in the PR body and skip automatic merge.
- `dev:verifier`, once for each git target, with its directory, its base commit, and its AGENTS.md or CLAUDE.md.
- `dev:verifier`, once, for the brief's Verification checks of the git targets that the declared commands do not cover. Tell it to run each check and report it as a command. Give it no base commit.
- One `general-purpose` agent for the Verification checks of each target that is not a git repo. That agent has the tools of the system, which `dev:verifier` does not have. Tell it to change nothing, and to return the JSON of `dev:verifier`.

Do not give an agent a Verification check that the brief puts after the merge.

In rounds 2 and 3, also give the reviewers and the verifiers the `pre_existing` results of the earlier rounds. These results include the `pre_existing` list of `dev:finding-checker`.

An **engine** is the agent program and model family that runs a reviewer role, Claude Code or Codex. Tag each finding with the engine that raised it: `claude`, `codex`, or `claude, codex`. Show a finding once when both engines raise it for the same class at the same location.

If a reviewer returns a `blocking` or `discrepancy` finding, start `dev:finding-checker` once. Give it these findings of all reviewers, the diff file, and the brief. Also give it the root, the base commit, and the AGENTS.md or CLAUDE.md of each changed repo. If it returns no JSON, treat each finding as confirmed.

A **design question** is a finding with the verdict `brief_conflict`. The brief requires the code that the finding reports. A patch cannot fix it, so it is not open. It is a question for the human.

An **open** finding is a finding that `dev:finding-checker` did not refute, and that is not a design question. A `pre_existing` item is not a finding. A `pre_existing` item and a refuted finding start nothing. Keep each one for the `<details>` block of the PR body.

Then decide:

| Result | Next |
|---|---|
| a design question | stop, status `blocked`. The human answers the question, and the brief changes |
| a finding with the class `too large to review`, with any verdict | stop, status `blocked`. Tell the user to change the brief with `productivity:orchestrate`. Do not split the change |
| an open `discrepancy` | stop, status `blocked`. The plan is wrong, and a patch cannot fix it |
| an open `blocking` finding, or a red or `could_not_run` verifier | next round patches |
| `quality_note` or `nit` only, or nothing open | `pass` |

The first build is round 1. The run has at most 3 rounds. If round 3 does not pass, the status is `rounds_spent`.

## Hand back

1. If the status is `pass`, push each branch that has a commit after its base. Open one draft PR in each changed repo. The title follows the repo's PR rule. Write the body by the PR body rule of `personal:work-like-mehrdad`.
   - If Codex was switched on and a Codex role did not run in the last round, the body starts with its `Codex review did not run` line.
   - Each finding in the body keeps its engine tag.
   - The body names the ticket by title. In a private repo, it also names the path of the ticket from the repo root, such as `.initiatives/<initiative>/tickets/<file>.md`, because `productivity:sweep` finds the PR by that path. A clone in the scratchpad does not change that path. In a public repo, the body names no path, by the Private data rule of `personal:work-like-mehrdad`. Without a ticket, the body gives the change in one sentence.
   - The body lists each Verification check that the brief puts after the merge.
   - A section `Open PR conflicts` lists each item of `open_prs.conflicts` of `blast-radius` of each engine in the last round, with the open PR number and the conflict. It has the line `<engine>: open PRs not checked` for each engine whose `open_prs.checked` is `no`. It says that the PR that merges second must handle it. It is above the `<details>` block, and it does not count in the 50 words. If no item and no such line exists, leave out the section.
   - A section `Choices made while building` lists each choice of the last round that matches the critical list of `productivity:settle-decisions`. It has one line for each choice. It is above the `<details>` block, and it does not count in the 50 words. If no choice matches, leave out the section.
   - One `<details>` block at the end holds the `what_it_does`, `safety_fact`, `cleared`, and `before_merge` of `blast-radius` of each engine in the last round. It holds the verifier evidence, each open `quality_note`, and each `pre_existing` item. It holds each refuted finding with the evidence of `dev:finding-checker`. It holds each choice of the last round that does not match the critical list, one line each. Without a ticket, it also holds the brief.
2. If the status is `pass`, follow the Merge section. The step is done when the PR is merged, or when it stays a draft for the user.
3. Report the status: `pass`, `blocked`, or `rounds_spent`. Then list each design question, with the line of the brief that requires the code. If the status is not `pass`, then give the blocker or the open findings, in this order: `discrepancy`, `blocking`, red checks. Then group the open `quality_note` items by the rule that they break, one line for each rule with its instances. When a blocker names a decision, list the options for the user. If the status is `pass`, say `merged` or `not merged`. For `not merged`, give the reasons that the PR waits for the user.
4. If the status is `pass` and the run used more than one round, list each `blocking` finding that a patch round fixed. Write each one as the condition, boundary, or invariant that the first build missed. Do not name a path, a line, or code. For example, write "A token without an aud claim is valid input and must return 401", not "verify.ts:42 has no null check".
5. Give the PR links, or the Verification evidence for a target that is not a git repo. If the status is not `pass`, give each branch and its directory instead of PR links. Give the rounds spent and the implementation model of each round when the host exposes it. Report when round 3 had no configured escalation model, or when the host rejected it. List each Verification check that the brief puts after the merge. Give each second-engine review that did not run in the last round, with its reason. Name each Codex clone that a round kept.

A draft PR is complete, and the reviewer and the verifier passed it. It is a draft so that the user reads it before other people do. Merge only by the Merge section.

## Merge

Merge runs only when each condition below holds. Otherwise, skip it, and the PR stays a draft for the user.

- The run opened exactly one PR, and every target of the brief is a git repo.
- If Codex was switched on, each Codex role ran in the last round. A switched-off Codex review does not stop the merge.
- Each requested second-engine review ran. Native reviewers on one engine cannot satisfy a request for two engines.
- The run is not part of `orchestrate fire`. A session can set `approved:` with no human, so that PR waits for a human merge.
- The AGENTS.md or CLAUDE.md of that repo on the base branch has the line `**fire can auto-merge.**`. Run `git fetch origin`, then read the file with `git show origin/<base branch>:<file>`. The PR branch can change the file, so its copy does not count.

Name the PR by its URL in each `gh` command. Without it, `gh` acts on the PR of the current branch.

1. Run `git rev-parse HEAD` on the PR branch. The output is the judged head. Start `dev:merge-judge`. Give it the diff file and the brief. Also give it the verifier results, the `blast-radius` result of each engine, and the open findings of the last round. Give it the AGENTS.md or CLAUDE.md of the base branch. The step is done when it returns its JSON.
2. Treat the verdict as `human` if it is not `auto`, if an item applies, or if there is no JSON. For `human`, put the reasons at the top of the PR body, and stop. Without reasons, write "No verdict from merge-judge."
3. Run `gh pr ready`. Then run `gh pr checks --watch --required`. If the shell stops it at its time limit, run it again. The error `no checks reported` or `no required checks reported` means that the repo has no required check. The step is done when the command exits 0 or shows one of these errors.
4. Run `gh pr merge --squash --match-head-commit <judged head>`. Do not add `--auto`. The step is done when the command exits 0.
5. If `gh pr ready` fails, a required check fails, or step 4 fails, the PR does not merge. Run `gh pr ready --undo`. Put the failed check or the error at the top of the PR body.
