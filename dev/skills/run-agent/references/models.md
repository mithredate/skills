# Model environment variables

Set the model variables in the configuration of the host. Read a model with one command:

```sh
printenv DEV_IMPLEMENTER_MODEL
```

On Claude Code, set them in the `env` block of a settings file. The Agent tool takes an alias such as `opus`, not a full model ID. An alias moves to the newest model of its family:

```json
{
  "env": {
    "DEV_IMPLEMENTER_MODEL": "opus",
    "DEV_ESCALATION_MODEL": "fable"
  }
}
```

On Codex, set them in a `config.toml`. A Codex model ID holds its version, so check the IDs when OpenAI releases a model:

```toml
[agents]
default_subagent_model = "gpt-6.2-sol"
default_subagent_reasoning_effort = "high"

[shell_environment_policy.set]
DEV_IMPLEMENTER_MODEL = "gpt-6.2-sol"
DEV_ESCALATION_MODEL = "gpt-6.3-astra"
```

Other roles use the same naming rule, such as `DEV_BRIEF_JUDGE_MODEL` or `DEV_VERIFIER_MODEL`.
An unset variable leaves the native default in place. On Claude Code, that is the model of the role file, then `CLAUDE_CODE_SUBAGENT_MODEL`, then the model of the session. On Codex, it is the model of the role file, then `agents.default_subagent_model`, then the model of the session.
So an implementer with no variable can run on a smaller model than the session.
The host's environment filters and model restrictions still apply.

Sources: [Claude subagent models](https://code.claude.com/docs/en/sub-agents#choose-a-model),
[Codex subagents](https://learn.chatgpt.com/codex/agent-configuration/subagents), and
[Codex shell environment policy](https://learn.chatgpt.com/docs/config-file/config-advanced#shell-environment-policy).
