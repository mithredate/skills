# Model environment variables

Set the model variables in the configuration of the host. Read a model with one command:

```sh
printenv DEV_IMPLEMENTER_MODEL
```

On Claude Code, set them in the `env` block of a settings file. Managed settings outrank the other files. The Agent tool takes an alias such as `opus`, not a full model ID:

```json
{ "env": { "DEV_IMPLEMENTER_MODEL": "opus" } }
```

On Codex, `[shell_environment_policy.set]` in `~/.codex/config.toml` sets a variable. `fire` stops there before the build, so no implementer reads one yet.

`DEV_ESCALATION_MODEL` is the model of the implementer in round 3 of `fire`. If it is unset, round 3 uses `DEV_IMPLEMENTER_MODEL`.
Other roles use the same naming rule, such as `DEV_BRIEF_JUDGE_MODEL` or `DEV_VERIFIER_MODEL`.
Each other unset variable leaves the native default in place. On Claude Code, that is the model of the role file, then `CLAUDE_CODE_SUBAGENT_MODEL`, then the model of the session. On Codex, it is the model of the role file, then `agents.default_subagent_model`, then the model of the session.
So an implementer with no variable can run on a smaller model than the session.
The host's environment filters and model restrictions still apply.

Sources: [Claude subagent models](https://code.claude.com/docs/en/sub-agents#choose-a-model),
[Codex subagents](https://learn.chatgpt.com/codex/agent-configuration/subagents), and
[Codex shell environment policy](https://learn.chatgpt.com/docs/config-file/config-advanced#shell-environment-policy).
