#!/usr/bin/env bash
# Reach proof for Ponytail's execute-point contributions (issue #3).
#
# Two independent claims, both required:
#   1. resolver  — the capability publishes exactly one byte-identical fragment per execute point.
#   2. host      — the installed gsd-core workflow has no landing site for those fragments,
#                  so they reach the orchestrator's context and neither target agent.
# Claim 2 is asserted against a positive control (the planner landing site) so that a probe
# broken by upstream rewording fails loudly instead of reporting a false absence.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CAPABILITY_SOURCE="$REPO_ROOT"
MANIFEST="$CAPABILITY_SOURCE/capability.json"
SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }

. "$REPO_ROOT/hooks/gsd-tools.sh"
STATUS=0; gsd_tools >/dev/null 2>&1 || STATUS=$?
[ "$STATUS" -ne 127 ] || fail "gsd-tools 1.25.0 or later is required"
GSD_ENTRY="${_GSD_TOOLS_ARGS[1]:-$(command -v gsd-tools)}"

# `readlink -f` is GNU; this suite already assumes GNU coreutils, and CI runs ubuntu-latest.
# Both shipped layouts put workflows next to bin/ under one gsd-core root:
# npm `package/gsd-core/{bin,workflows}` and the Codex install `<home>/gsd-core/{bin,workflows}`.
GSD_ROOT="$(dirname "$(dirname "$(readlink -f "$GSD_ENTRY")")")"
WORKFLOWS="$GSD_ROOT/workflows"
EXECUTE_WORKFLOW="$WORKFLOWS/execute-phase.md"
PLAN_WORKFLOW="$WORKFLOWS/plan-phase.md"
[ -f "$EXECUTE_WORKFLOW" ] || fail "no execute-phase workflow under $WORKFLOWS"
[ -f "$PLAN_WORKFLOW" ] || fail "no plan-phase workflow under $WORKFLOWS"

# --- claim 1: static declaration -------------------------------------------------

assert_static_contract() {
  local point="$1" role="$2" fragment="$3"
  [ -f "$CAPABILITY_SOURCE/$fragment" ] || fail "$role fragment missing at $fragment"
  jq -e --arg point "$point" --arg role "$role" --arg fragment "$fragment" '
    [.contributions[] | select(
      .point == $point and .into == $role and
      .produces == [] and .consumes == [] and
      .fragment.path == $fragment and
      .when == "ponytail.enabled" and
      .configValues.level == "ponytail.level" and
      .onError == "skip"
    )] | length == 1
  ' "$MANIFEST" >/dev/null || fail "$point -> $role contribution contract differs"
}

assert_static_contract execute:wave:pre executor fragments/executor-ladder.md
assert_static_contract execute:post verifier fragments/verifier-ladder.md
pass "execute-point contributions declare one role-tailored fragment each"

# --- claim 1: real resolver ------------------------------------------------------

write_config() {
  jq -n --argjson enabled "$1" --arg level "$2" \
    '{runtime:"codex", ponytail:{enabled:$enabled, level:$level}}' \
    > "$PROJECT/.planning/config.json"
}

# One install, one consent record. Consent hashes the capability bundle, not the project
# config, so every enabled/disabled and level case reuses it by rewriting config alone.
PROJECT="$SCRATCH/project"
GSD_HOME_DIR="$SCRATCH/gsd-home"
mkdir -p "$PROJECT/.planning" "$GSD_HOME_DIR"
git -C "$PROJECT" init -q
write_config true full
GSD_HOME="$GSD_HOME_DIR" gsd_tools capability install "$CAPABILITY_SOURCE" \
  --scope project --yes --cwd "$PROJECT" --raw >/dev/null

count_hooks() {
  GSD_HOME="$GSD_HOME_DIR" gsd_tools loop render-hooks "$1" --raw --cwd "$PROJECT" \
    | jq --arg role "$2" '[.activeHooks[]? | select(.capId == "ponytail" and .kind == "contribution" and .into == $role)] | length'
}

assert_enabled_fragment() {
  local point="$1" role="$2" fragment="$3" level="$4" raw hook
  raw="$(GSD_HOME="$GSD_HOME_DIR" gsd_tools loop render-hooks "$point" --raw --cwd "$PROJECT")"
  [ "$(printf '%s' "$raw" | jq -r '.point')" = "$point" ] || fail "render envelope point differs from $point"
  [ "$(printf '%s' "$raw" | jq --arg role "$role" '[.activeHooks[]? | select(.capId == "ponytail" and .kind == "contribution" and .into == $role)] | length')" = 1 ] \
    || fail "expected exactly one active Ponytail $role contribution at $point"
  hook="$(printf '%s' "$raw" | jq -c --arg role "$role" '.activeHooks[]? | select(.capId == "ponytail" and .kind == "contribution" and .into == $role)')"
  [ "$(printf '%s' "$hook" | jq -r '.configValues.level')" = "$level" ] \
    || fail "resolved level differs for $point at $level"
  printf '%s' "$hook" | jq -jr '.fragment.inline' | cmp -s "$CAPABILITY_SOURCE/$fragment" - \
    || fail "rendered $role fragment differs from source at $level"
}

for level in lite full ultra; do
  write_config true "$level"
  assert_enabled_fragment execute:wave:pre executor fragments/executor-ladder.md "$level"
  assert_enabled_fragment execute:post verifier fragments/verifier-ladder.md "$level"
done
pass "real registry exposes one byte-identical execute fragment per point for every public level"

write_config false full
[ "$(count_hooks execute:wave:pre executor)" = 0 ] || fail "disabled Ponytail exposed an executor contribution"
[ "$(count_hooks execute:post verifier)" = 0 ] || fail "disabled Ponytail exposed a verifier contribution"
pass "disabled Ponytail is silent at both execute points"

# --- claim 2: host reach ---------------------------------------------------------

DISPATCH='inject every `kind == "contribution"` fragment'

# Anchored, not a bare count: each wave point's own hook envelope must be followed by the
# dispatch instruction, so two dispatch lines placed at other points cannot satisfy this.
assert_dispatch_at() {
  awk -v anchor="render-hooks $1 " -v needle="$DISPATCH" '
    index($0, anchor) && /--raw/ { at = NR }
    at && NR > at && NR <= at + 12 && index($0, needle) { found = 1 }
    END { exit(found ? 0 : 1) }
  ' "$EXECUTE_WORKFLOW" \
    || fail "host execute workflow does not dispatch contributions at $1; gsd-core 1.25.0 or later is required"
}
assert_dispatch_at execute:wave:pre
pass "host dispatches contributions at execute:wave:pre"

# The execute workflow delegates to step files, so probe the whole tree, not the entry file.
EXECUTE_TREE=("$EXECUTE_WORKFLOW" "$WORKFLOWS/execute-plan.md" "$WORKFLOWS/execute-phase")
# Every path must exist: a silent grep miss would otherwise read as a clean absence.
for path in "${EXECUTE_TREE[@]}"; do
  [ -e "$path" ] || fail "execute workflow tree is incomplete at $path; the reach probe would report absence without looking"
done
# Any quote style and both equality spellings, so a reworded landing site is still caught.
# `$` covers a variable-bound role, e.g. `into == $ROLE`.
ROLE_SELECT='into[[:space:]]*===?[[:space:]]*["'"'"'$]'

# Positive control: this is how upstream spells role selection where a landing site does exist.
grep -Eq "$ROLE_SELECT" "$PLAN_WORKFLOW" \
  || fail "landing-site probe matched no role selection in the plan workflow; upstream reworded it and this probe is now blind"
pass "landing-site probe detects the planner landing site"

HIT="$(grep -Ern 'into[[:space:]]*===?[[:space:]]*(["'"'"']executor|\$)' "${EXECUTE_TREE[@]}" || true)"
[ -z "$HIT" ] \
  || fail "execute workflow tree now selects a contribution role: $HIT — re-verify reach, then update NOTES.md and README.md in the same change"

# Second, syntax-independent predicate: an executor landing site must consume the wave:pre envelope,
# which today is referenced only where it is assigned.
[ "$(grep -Fc WAVE_PRE_HOOKS_JSON "$EXECUTE_WORKFLOW")" = 1 ] \
  || fail "WAVE_PRE_HOOKS_JSON reference count changed — an executor landing site may consume it; re-verify reach, then update NOTES.md and README.md in the same change"
pass "no executor landing site: the executor contribution remains undelivered"

# The verifier landing site (gsd-core >= 1.23.0, #5984) reads execute:post only.
VERIFY_STEP="$WORKFLOWS/execute-phase/steps/verify-phase-goal.md"
# An installed tree carries VERSION; the npm package carries package.json one level up.
VERSION="$(cat "$GSD_ROOT/VERSION" 2>/dev/null || jq -er .version "$GSD_ROOT/../package.json")" \
  || fail "no gsd-core version under $GSD_ROOT"
IFS=. read -r MAJOR MINOR _ <<<"$VERSION"
if [ "$MAJOR" -gt 1 ] || [ "$MINOR" -ge 23 ]; then
  grep -Fq 'x.into==="verifier"' "$VERIFY_STEP" && grep -q 'render-hooks execute:post .*--raw' "$VERIFY_STEP" \
    || fail "verifier landing site at execute:post is gone or reworded; re-verify reach"
  pass "verifier landing site reads the execute:post contribution"
else
  pass "host predates the verifier landing site (gsd-core < 1.23.0)"
fi

# --- documentation must match the evidence ---------------------------------------

NOTES="$CAPABILITY_SOURCE/NOTES.md"
for text in 'no executor landing site' 'gsd-core 1.23.0' 'open-gsd/gsd-core#4350' 'superseded by #4740'; do
  grep -Fq "$text" "$NOTES" || fail "NOTES omits reach contract: $text"
  grep -Fq "$text" "$REPO_ROOT/README.md" || fail "README omits reach contract: $text"
done
! grep -Fq 'Tracked upstream as open-gsd/gsd-core#4350' "$NOTES" "$REPO_ROOT/README.md" \
  || fail "docs still call closed #4350 tracked upstream"
grep -Fq 'test-execute-contributions.sh' "$REPO_ROOT/.github/workflows/ci.yml" \
  || fail "CI does not run the execute-point reach test"
CI="$REPO_ROOT/.github/workflows/ci.yml"
grep -Eq "gsd: \['1\.(1[3-9]|[2-9][0-9]+)\.[0-9]+', 'latest'\]" "$CI" \
  || fail "CI matrix lacks a supported gsd-core floor plus a latest canary"
grep -Fq "@opengsd/gsd-core@\${{ matrix.gsd }}" "$CI" || fail "CI does not install the matrix gsd-core"
grep -Fq "continue-on-error: \${{ matrix.gsd == 'latest' }}" "$CI" || fail "CI latest canary can block merges"
grep -Fq 'permissions:' "$CI" && grep -Fq 'timeout-minutes:' "$CI" || fail "CI lacks least-privilege permissions or a job timeout"
grep -Fq 'branches: [main]' "$CI" || fail "CI push trigger is unrestricted and double-runs pull requests"
pass "documentation and CI still carry the reach statements this test proves"

printf '%s\n' 'ALL PASS'
