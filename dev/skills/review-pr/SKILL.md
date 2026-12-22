---
name: review-pr
description: Use when asked to review a PR or a branch, to check the open PRs assigned to the user, or to judge if a change is ready to merge.
argument-hint: "<PR number | branch> [--inline | --fresh] [--codex | --no-codex]"
---

# Review a PR

First actions: call the Skill tool with `personal:work-like-mehrdad`, `personal:code-like-mehrdad`, and `dev:run-agent`.

**Arguments:** $ARGUMENTS. The argument is a PR number or a branch name. With no argument, list the open PRs that ask for your review with `gh search prs --review-requested=@me --state=open`. Then ask which one to review. Add `--inline` or `--fresh` to force a mode. When no flag is given, the mode follows the author. Add `--codex` or `--no-codex` to switch the Codex review on or off for this session.

Review stance, order of findings, and the verify-don't-trust rule come from `personal:code-like-mehrdad`. The checklists are [../../agents/pr-reviewer.md](../../agents/pr-reviewer.md), [../../agents/security-reviewer.md](../../agents/security-reviewer.md), and [../../agents/blast-radius.md](../../agents/blast-radius.md). Each file is also the system prompt of its agent. The human decides whether to merge.

An **engine** is the agent program and model family that runs a reviewer role, Claude Code or Codex. A **four-eyes review** runs each of the three checklists on both engines for the same diff. The first review uses the engine of the host. The optional second-engine review follows the Codex section below. Report an engine that did not run; one engine cannot count as two.

## Gather

1. Run `gh pr view <n> --json title,body,author,baseRefName,headRefName,headRefOid`. Write the diff to a file with `gh pr diff <n> > <scratch>/pr-<n>.diff`. When there is no PR for the branch, run `git fetch origin`, then use `git diff origin/main...<branch>` instead. A local `main` can be behind `origin/main`. A reviewer reads this file.
2. Get the **base commit**, the merge base of the PR head and the base branch. Run `gh api 'repos/{owner}/{repo}/compare/<baseRefName>...<headRefOid>' --jq .merge_base_commit.sha`. When there is no PR, run `git merge-base origin/main <branch>`.
   Get the **head commit**. For a PR, it is `headRefOid`. If the branch is not checked out, run `git fetch origin pull/<n>/head` to get it. When there is no PR, run `git rev-parse <branch>`.
3. The brief is the `## Brief` section of the `orchestrate` ticket that the PR body names, or of the PR body itself. When there is no brief, the intent comes from the PR body and the Jira ticket named in the title or branch. Use the Atlassian MCP to get the Jira ticket.
4. Check the kind of PR. A `fix` prefix or a bug ticket makes it a **bugfix**. If the PR is a bugfix, write down the root cause that the diff implies before you judge the fix. A fix that only addresses a symptom is a `discrepancy`.

## Choose the mode

- If the PR author is someone else, use **inline** mode. The context is fresh already. A spawned agent would rebuild it for nothing.
- If the PR author is the user, an agent of the user wrote the code. Use **fresh** mode. An agent that wrote code cannot review that code well.
- If `--inline` or `--fresh` appears in the arguments, use that mode.
- On Codex, always use **inline** mode, also with `--fresh`, because `dev:run-agent` starts no named role there. If the arguments hold `--fresh`, say in the report that the review ran inline. If the author is the user, also say that the reviewer had no fresh context.

## Codex: the second engine

This section starts Codex from Claude Code. On Codex, the session itself already uses Codex, so do not start Codex again as a second engine.
If a second engine is requested on Codex, report `Claude review did not run: no Claude review is configured`.
That review is not a four-eyes review.

Codex runs only when `CODEX_REVIEW` is `on`. Any other value, or no value, switches it off. A machine sets the value in the `env` of `~/.claude/settings.json`. The **session value** is the value that `--codex` or `--no-codex` sets, or that the user sets in words in the session. The session value wins over the value of the machine. With no session value, run `printenv CODEX_REVIEW` to get the value of the machine.

On Claude Code, start [scripts/codex-review.sh](scripts/codex-review.sh) at the start of the review, in parallel with the other work of the mode.

1. Write a context file in the scratchpad. Put in it the inputs that `dev:pr-reviewer` gets, other than the diff file and the repo root. Write each input as text, not as a path. Codex cannot read a path under `$HOME`.
2. Run `CODEX_REVIEW=<on or off> "${CLAUDE_SKILL_DIR}/scripts/codex-review.sh" <out-dir> <repo-dir> <head commit> <base commit> <diff-file> <context-file>` with the Bash tool. Copy the script path exactly. A relative path can run a script of the checkout under review with the sandbox off. Set `run_in_background: true`. If the value is `on`, also set `dangerouslyDisableSandbox: true`. Codex fails in the sandbox, and the permission mode reviews the call. The out-dir is a new folder in the scratchpad, outside `$HOME`. The repo-dir is the directory of the branch, or the repo that holds the head commit.
3. Wait for the script to exit. For each role, it prints the path of a JSON result or `Codex review did not run: <reason>`. If the call is denied, write `Codex review did not run: the call was denied` for each role.

The step is done when each role has a JSON result or a reason. Each role reviews a clone of its own at the head commit, in the out-dir. The script deletes each clone. It prints `Codex clone kept: <path>` when a delete fails.

## Inline: the main session reviews

**Design baseline.** The repo, the ticket, or the PR can name an ADR or a design document. If one does, judge the design of the change against it first. A review that only checks the fit with the ticket says nothing about whether the design is sound. Fit with the ticket is one line of the review.

On Claude Code, start the optional Codex script before you review. Apply both lenses of `pr-reviewer.md` to the diff yourself. Then apply `security-reviewer.md` as a second checklist. Then follow the steps of `blast-radius.md`. Read outside the diff only for the reasons that the checklists name. Use `grep` for this, not whole-file reads. If the branch is checked out, run the declared commands yourself. For a command that fails, follow the Base run section of [../../agents/verifier.md](../../agents/verifier.md) with the base commit. If the branch is not checked out, use the head commit in place of `HEAD` in each step, run no proof on the checked-out code, and state that verification and the proof did not run.

## Fresh: three reviewers, one verifier

Start the four roles below in parallel by `dev:run-agent`. Use their configured models and keep their tool restrictions.
On Claude Code, also start the optional Codex script. Wait for every started agent and script to finish.
If a required native role cannot start or return its result, report the review as incomplete and name the cause.

- `dev:pr-reviewer` (20 turns, no shell). Give it the diff file path, the brief text, and the PR title and body. Also give it the ticket context that you gathered, and the repo root. Also give it the path of the repo's AGENTS.md or CLAUDE.md. Also give it the rubrics `references/code.md` and `references/testing.md` of `personal:code-like-mehrdad`. Also give it the reference of each language of the diff. Its input is the diff, not the repo. It can use Context7 for one library-documentation check.
- `dev:security-reviewer` (20 turns, no shell). Give it the same inputs as `dev:pr-reviewer`.
- `dev:verifier` (16 turns). Give it the base commit. If the branch under review is checked out, give it the directory that holds the branch. If the branch is not checked out, spawn it with `isolation: "worktree"`. Then its working directory is a new worktree, and the prompt names no directory. Tell it to run `git fetch origin pull/<n>/head` and `git switch --detach FETCH_HEAD` there first. If isolation or either command fails, tell it to run no declared command and return `could_not_run`.
- `dev:blast-radius` (40 turns, with a shell). Give it the same inputs as `dev:pr-reviewer`, and the base commit. Give it the directory of the branch, or isolate it the same as `dev:verifier`.

A red verifier verdict is a `blocking` finding. Report a `could_not_run` verdict as such. Do not report it as green.

## Report

Before you report a `blocking` or `discrepancy` finding of an agent or of Codex, read its cited lines and check its claim. Move a finding that the code refutes to a refuted list, with the evidence.

Tag each finding with the engine that raised it: `claude`, `codex`, or `claude, codex`. Show a finding once when both engines raise it for the same class at the same location. Give it both tags.

Put the blast radius before the findings. Give it for each engine: the safety fact, the step where its proof stopped, and the proof. If the two safety facts differ, show both. After the blast radius, list each item of `open_prs.conflicts` of each engine: the open PR number, the conflict, and the proof. State that the PR that merges second must handle it. If `open_prs.checked` is `no`, write `<engine>: open PRs not checked`. For each Codex role that did not run, write `<role>: Codex review did not run: <reason>`. Name each Codex clone that the script kept. List findings in this order: `discrepancy`, then `blocking`, then `quality_note`, then at most five `nit` entries. State a count of the remaining nits. Write a `blocking` or `discrepancy` finding as its bug class and each instance. Then list each `pre_existing` item of the reviewers and the verifier, and the refuted list. Every entry keeps its relative path. Write findings by the rules of `productivity:unslop`. If the PR is a bugfix, put the root-cause line first. The fresh mode ends with a cost line. This line gives the token figure that each agent result reports, and the sum of the figures.

Post to GitHub only when the user asks for it. Post one review with the same content. Write it in the voice that the repo's conventions specify.
