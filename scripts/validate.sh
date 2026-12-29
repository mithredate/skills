#!/usr/bin/env bash
# Validate the marketplace manifest and every plugin in the repo using the
# official `claude plugin validate` command, plus structural checks that the
# official validator does not cover. Exits non-zero if any check fails, or if it
# skips a check of a mod.
# Used by CI; also safe to run locally before committing.
set -euo pipefail

cd "$(dirname "$0")/.."

for tool in claude jq node; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "✘ \`$tool\` not found on PATH." >&2
    exit 127
  fi
done

failed=0
manifest=.claude-plugin/marketplace.json
TYPESCRIPT_VERSION=7.0.2
# The sandbox reports each blocked telemetry host, which hides the real blocks.
export DISABLE_TELEMETRY=1

# The repo root is a marketplace, not a plugin. A root plugin.json makes
# installers treat the root as one empty plugin named "skills" and ignore
# the real plugins in subdirectories.
if [ -f .claude-plugin/plugin.json ]; then
  echo "✘ .claude-plugin/plugin.json must not exist at the repo root (root is a marketplace)."
  failed=1
fi

echo "→ marketplace (.)"
claude plugin validate . || failed=1

# Each top-level subdir with .claude-plugin/plugin.json is a plugin.
for plugin_json in */.claude-plugin/plugin.json; do
  plugin_dir=$(dirname "$(dirname "$plugin_json")")
  echo
  echo "→ plugin: $plugin_dir"
  claude plugin validate "$plugin_dir" || failed=1
  if ! jq -e --arg src "./$plugin_dir" '.plugins[] | select(.source == $src)' "$manifest" >/dev/null; then
    echo "✘ $plugin_dir is not registered in $manifest (source \"./$plugin_dir\")."
    failed=1
  fi
done

# Every skill path listed in the manifest must exist.
echo
echo "→ listed skills"
while read -r skill_path; do
  if [ ! -f "$skill_path/SKILL.md" ]; then
    echo "✘ $manifest lists $skill_path but $skill_path/SKILL.md does not exist."
    failed=1
  fi
done < <(jq -r '.plugins[] | .source as $s | (.skills // [])[] | "\($s)/\(.)"' "$manifest" | sed 's#^\./##; s#/\./#/#')

echo
echo "→ skill descriptions"
scripts/check-descriptions.sh */skills/*/SKILL.md || failed=1

# Hook tests run the real hook with node:test.
echo
echo "→ hook tests"
node --test */hooks/*.test.mjs || failed=1

# Script tests run a script against a fake `claude` or `codex`, or fixed input, with no network.
echo
echo "→ script tests"
scripts/score-reviewer.test.sh || failed=1
scripts/score-writing.test.sh || failed=1
scripts/check-score-lines.test.sh || failed=1
scripts/check-descriptions.test.sh || failed=1
scripts/managed-settings.test.sh || failed=1
scripts/validate.test.sh || failed=1
dev/skills/review-pr/scripts/codex-review.test.sh || failed=1

# Mod tests run the hooks module against the engine's test kit. A later claude
# can drop `plugin test`, and CI must not pass with no mod tests.
echo
echo "→ mod tests"
if ! claude plugin --help 2>&1 | grep -E '^ +test\b' >/dev/null; then
  echo "✘ this claude has no \`plugin test\`; skipped mod tests."
  failed=1
else for hooks_json in */hooks/hooks.json; do
  if jq -e '.modules' "$hooks_json" >/dev/null; then
    plugin_dir=$(dirname "$(dirname "$hooks_json")")
    echo "  $plugin_dir"
    claude plugin test "$plugin_dir" || failed=1
  fi
done; fi

echo
echo "→ mod types"
# npx runs out of memory when the sandbox denies writes to ~/.npm/_npx.
npm_cache=$(mktemp -d "${TMPDIR:-/tmp}/validate-npm.XXXXXX")
# A cache that outlives the run can hold a tsc that a sandboxed call planted.
trap 'rm -rf "$npm_cache"' EXIT
for hooks_json in */hooks/hooks.json; do
  jq -e '.modules' "$hooks_json" >/dev/null || continue
  plugin_dir=$(dirname "$(dirname "$hooks_json")")
  # Without this, a failed load passes against the old types.
  rm -rf "$plugin_dir/.claude-plugin/types"
  # claude -p writes types only for a watched --plugin-dir. /reload-plugins makes no model call.
  CLAUDE_CODE_PLUGIN_DIR_WATCH=1 claude -p --strict-mcp-config --plugin-dir "$plugin_dir" /reload-plugins </dev/null >/dev/null 2>&1 || true
  if [ ! -f "$plugin_dir/.claude-plugin/types/tsconfig.json" ]; then
    echo "✘ this claude wrote no mod types; skipped the type check of $plugin_dir."
    failed=1
    # In a folder with no mod, `claude plugin test` prints why mods cannot load.
    (cd "$(mktemp -d)" && claude plugin test 2>&1 | head -2 | sed 's/^/    /') || true
    continue
  fi
  echo "  $plugin_dir"
  npm_config_cache="$npm_cache" npm_config_update_notifier=false npx --yes -p "typescript@$TYPESCRIPT_VERSION" tsc -p "$plugin_dir" || failed=1
done

echo
if [ "$failed" -ne 0 ]; then
  echo "✘ One or more validations failed."
  exit 1
fi
echo "✓ All validations passed."
