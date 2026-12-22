---
name: sweep
description: Use when the user says "sweep", "check the PRs", or "what changed" in a `.initiatives/` repo, or when `orchestrate` or `sup` calls it.
---

# Sweep

The tracker of an orchestrator repo is a record. It shows the world at the time a session last wrote it. A link to a PR, an issue, a page, or a thread shows the world now. Sweep makes the record match the world. The file format of the tracker belongs to `productivity:orchestrate`.

The caller names a mode:

- **write** mode: the caller edits the tracker files, then commits. Orchestrate uses this mode.
- **report** mode: the caller prints the result table and writes nothing. Sup uses this mode.

## Sources

`.initiatives/sources.md` lists each host that the tracker links to. Sweep owns this file.

```markdown
# Sources

| Host | Holds | Live |
|---|---|---|
| `github.com/<org>` | PRs, issues | yes |
| `<team>.atlassian.net` | Jira issues, Confluence pages | yes |
| `docs.<vendor>.com` | vendor docs | no |
```

A **live link** is a link to a host with `Live: yes`. Set `Live` to `yes` for a host whose items can change the state of a ticket. Examples are PRs, issues, pages that people edit, and threads. Set `Live` to `no` for any other host, such as vendor docs. The `no` rows stop the same host from showing as new in every session.

## Live links

1. For each initiative that the caller names, collect these files:
   - the row of the initiative in `.initiatives/README.md`
   - the Notes section of `initiative.md`
   - each ticket with `status: open`
   - each closed ticket with a `## Brief` section
2. Get every link from these files.
   ```bash
   grep -oHE 'https?://[^] )>"]+' <files> | sort -u
   ```
3. Match each link to the longest Host in `sources.md`. Skip a link whose host has `Live: no`.
4. If no Host matches a link, the host is new. Give the host one row in the result table, with the place `sources.md`. If `sources.md` is missing, every host is new.
5. If a ticket has a `## Brief` with a git repo in its Targets line, and no PR link, search for the PR with `gh search prs "<initiative dir>/tickets/<file>.md" --repo <target repo>`. The path starts below `.initiatives/`, because an older PR body names another tracker folder. `dev:fire` names the full path in each PR body of a private repo. A PR body in a public repo names no path, so mark such a ticket "check by hand" instead of the search.
6. If a `waiting` row has no link, mark the row "check by hand".

The step is done when each live link is listed with the file that holds it, and each new host has a row.

## Check

Check all live links in parallel. Use the MCP tool or the CLI that the session has for the host. Compare the status, the last edit, and the comments after the last time that the record gives for the link. For a PR, compare the review state and the CI state too. A comment or an edit after that time is new. If the record gives only a date, a comment or an edit on that date is new too. Read the body of each new comment and each new edit.

An **update** is a state that the host owns, such as a PR merge, a review, the CI state, or a ticket status. The date and the author of a new comment are updates too. A statement by another person or a bot that is not an update is a claim, by the definition in `productivity:settle-decisions`. List each claim that a new comment or a new edit holds, with its link.

For a GitHub PR, use `gh pr view <url> --json state,reviewDecision,mergedAt,statusCheckRollup,body,comments,reviews`. For its inline review comments, use `gh api --paginate repos/<owner>/<repo>/pulls/<n>/comments`.

If the session has no tool for the host, mark the link "not checked" and give the reason. These calls only read, so a retry needs no approval. If a call fails, retry it, or use another tool for the host. If it still fails, mark the link "not checked" and give the reason. Do not guess the state.

The step is done when each live link has a state or a "not checked" mark, and you have listed each claim.

## Session items

Use this section only at the end of an orchestrate session. List each answer from the user, each fact that you found, and each new term. For each item, name its place: a ticket resolution, a new ticket, Not yet specified, Out of scope, the Notes of the initiative, or a follow-up in `.followups.md`. A child session of `orchestrate run` names a follow-up in its final report instead.

## Result

Write one table. It has one row for each live link whose state is different from the record, one row for each new host, and one row for each session item.

| Item | The record says | Now | Place |
|---|---|---|---|
| [Subscription spec PR](https://github.com/org/repo/pull/12) | waiting Amin since 2026-10-03 | approved 2026-10-04 | index row, status `open` |
| `acme.atlassian.net` | not in `sources.md` | Jira issues, Live `yes` | `sources.md` |

For a live link, the Now column holds only an update. For a new host, the Now column gives what the host holds and the Live value by the rule in Sources. A live link whose state matches the record gets no row. After the table, give the number of links checked and the number of claims for each initiative. Then list each link marked "not checked" or "check by hand".

- In write mode, write each row to its place. Give each claim and its link to the caller. The step is done when each row is written.
- In report mode, print the table and write nothing. Print no claim.
