# Skills

![The workflow from a request to a merged PR](workflow.svg)

## Installation

1. Run `claude` in any repo.
2. Run `/plugin marketplace add mithredate/skills`.
3. Run `/plugin` with no name. It opens the Discover tab, which lists the plugins of the marketplaces that you added.
4. Run `/plugin install <plugin-name>@skills` for each plugin that you want.

The official guide is [Install and manage plugins](https://code.claude.com/docs/en/discover-plugins).

`managed-settings.json` at the repo root holds every machine-wide Claude Code setting, not only the sandbox. It turns on the Claude Code sandbox, sets the package cooldowns, and sets the default subagent model, the models of the `fire` implementer, and the permission mode. Its `SessionStart` hook points Go tools such as `gh` to the CA bundle of Homebrew. A plugin cannot turn on the sandbox. Run these commands to link the installed copy as the managed settings file, so that every session loads it. The `ln` command fails if a file is already at that path. If the file is your own old link, delete it with the command below, and run `ln` again. If your company put the file there, do not replace it.

```bash
sudo mkdir -p "/Library/Application Support/ClaudeCode"
sudo ln -sn ~/.claude/plugins/marketplaces/skills/managed-settings.json "/Library/Application Support/ClaudeCode/managed-settings.json"
```

Install the CA bundle of Homebrew. Without it, `gh` and other tools built with Go 1.27 or later fail TLS in the sandbox, and each call retries outside the sandbox. In that case, the hook tells each new session to run this command.

```bash
brew install ca-certificates
```

A company policy from the claude.ai admin console or from an MDM profile outranks this file. Claude Code then ignores most of this file, and only its `env` block still applies. It then also ignores the `SessionStart` hook, so `gh` fails TLS in the sandbox again. Run `/status` to check that the sandbox is still on.

To run sessions without the sandbox, delete the link. This also removes the default subagent model, the models of the `fire` implementer, and the permission mode.

```bash
sudo rm "/Library/Application Support/ClaudeCode/managed-settings.json"
```

Start a new session after you add or delete the link. `/status` warns that the link leads outside the system folder. This warning is expected.

`codex-config.toml` holds the models of the same agents for Codex. Without it, each Codex agent runs on the model of your session. Run these commands to link it as the system config of Codex. Your `~/.codex/config.toml` overrides it.

```bash
sudo mkdir -p /etc/codex
sudo ln -sn ~/.claude/plugins/marketplaces/skills/codex-config.toml /etc/codex/config.toml
```

## Machine setup

In 2026, attackers used hijacked maintainer accounts to publish malicious new versions on npm and PyPI. With these settings, npm, pnpm, and uv refuse a version that is younger than 7 days.

The managed settings link of `managed-settings.json` sets the cooldown for every Claude Code session. Its `env` block sets `npm_config_min_release_age`, `pnpm_config_minimum_release_age`, and `UV_EXCLUDE_NEWER`. These variables override the value in a project's `.npmrc` or `pnpm-workspace.yaml`. uv needs 0.9.17 or later to read the duration in `UV_EXCLUDE_NEWER`. A plugin cannot set package-manager config. For your own terminal, apply the settings below once on each machine.

| Tool | Setting | 7-day value | Minimum version | Command or config file |
|---|---|---|---|---|
| npm | `min-release-age` | `7` (days) | 11.10.0 | `npm config set min-release-age 7` |
| pnpm | `minimumReleaseAge` | `10080` (minutes) | 10.16.0 | `pnpm config set --global minimum-release-age 10080` |
| uv | `exclude-newer` | `"7 days"` | 0.9.17 | Add `exclude-newer = "7 days"` to `~/.config/uv/uv.toml` |

`min-release-age` needs npm 11.10.0 or later. Node 22 ships npm 10, which does not have the setting. Run `npm --version` before you set it.

For an urgent fix that is younger than 7 days, exclude only that package:

| Tool | Exclude setting | Minimum version | Example |
|---|---|---|---|
| npm | `min-release-age-exclude` | 11.17.0 | `npm install <pkg>@<version> --min-release-age-exclude=<pkg>` |
| pnpm | `minimumReleaseAgeExclude` | 10.19.0 | Add `<pkg>@<version>` to `minimumReleaseAgeExclude` in the project's `pnpm-workspace.yaml` |
| uv | `exclude-newer-package` | 0.9.25 | `uv add <pkg>==<version> --exclude-newer-package <pkg>=false` |

## Attribution

[`NOTICES.md`](NOTICES.md) lists the upstream source and the license of each vendored skill.
