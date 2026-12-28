#!/usr/bin/env bash
# Test the mod checks of scripts/validate.sh in a small marketplace with two
# mods, against a fake `claude`, `node`, and `npx`. Every other script that
# validate.sh runs is a stub that passes. Every file goes to a temp folder that
# the test deletes.
set -euo pipefail

cd "$(dirname "$0")/.."

tmp=$(mktemp -d "${TMPDIR:-/tmp}/validate-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/repo/scripts" "$tmp/repo/.claude-plugin"

stub() { mkdir -p "$(dirname "$1")" && printf '#!/usr/bin/env bash\n%s\n' "$2" >"$1" && chmod +x "$1"; }
while read -r script; do stub "$tmp/repo/$script" "exit 0"; done \
  < <(grep -oE '^(scripts|dev)/[^ ]+\.sh' scripts/validate.sh)
cp scripts/validate.sh "$tmp/repo/scripts/"
echo '{"plugins": [{"source": "./mod-a"}, {"source": "./mod-b"}]}' >"$tmp/repo/.claude-plugin/marketplace.json"
for mod in mod-a mod-b; do
  mkdir -p "$tmp/repo/$mod/.claude-plugin" "$tmp/repo/$mod/hooks"
  echo '{}' >"$tmp/repo/$mod/.claude-plugin/plugin.json"
  echo '{"modules": ["./register.ts"]}' >"$tmp/repo/$mod/hooks/hooks.json"
done

stub "$tmp/bin/node" "exit 0"
# Each fake names the mod that it got, so a case fails if validate.sh leaves out a mod.
stub "$tmp/bin/npx" 'echo "fake npx checked the types of ${!#}"; [[ $FAKE != type-error || ${!#} != mod-b ]]'
# In the sandbox, telemetry and MCP servers reach blocked hosts, so the fake
# refuses a call that does not turn them off.
stub "$tmp/bin/claude" '
[[ $DISABLE_TELEMETRY == 1 ]] || exit 1
case "$*" in
  "plugin --help") [[ $FAKE == no-plugin-test ]] || echo "  test [path]  Run the tests of a mod" ;;
  "plugin test "*) echo "fake claude ran the tests of $3"; [[ $FAKE != test-failure || $3 != mod-b ]] ;;
  "-p --strict-mcp-config --plugin-dir "*)
    [[ $FAKE != no-types ]] || exit 1
    mkdir -p "$4/.claude-plugin/types" && echo "{}" >"$4/.claude-plugin/types/tsconfig.json" ;;
  "-p "*) exit 1 ;;
esac'

failed=0
check() { # name, fake behavior, wanted exit code, wanted texts
  local name=$1 fake=$2 want=$3 code=0 out missing=
  shift 3
  out=$(cd "$tmp/repo" && env -u DISABLE_TELEMETRY PATH="$tmp/bin:$PATH" TMPDIR="$tmp" FAKE="$fake" scripts/validate.sh 2>&1) || code=$?
  for text in "$@"; do [[ $out == *"$text"* ]] || missing+=" \"$text\""; done
  if [[ $code == "$want" && -z $missing ]]; then
    echo "  ✓ $name"
  else
    echo "  ✘ $name: exit $code, want exit $want; missing texts:${missing:- none}"
    echo "$out" | sed 's/^/    /'
    failed=1
  fi
}

check "passes when claude runs the tests and writes the types of each mod" ok 0 "All validations passed." \
  "fake claude ran the tests of mod-a" "fake claude ran the tests of mod-b" \
  "fake npx checked the types of mod-a" "fake npx checked the types of mod-b"
check "fails on a failed test of the second mod" test-failure 1 "One or more validations failed."
check "fails on a type error in the second mod" type-error 1 "One or more validations failed."
check "fails when claude has no plugin test" no-plugin-test 1 "skipped mod tests"
check "fails when claude writes no types, and names each mod" no-types 1 \
  "skipped the type check of mod-a" "skipped the type check of mod-b"

exit "$failed"
