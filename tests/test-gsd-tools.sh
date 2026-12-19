#!/usr/bin/env bash
# Regression test for the gsd_tools() resolver under `set -u` with HOME unset.
# No framework: fail() records and continues so every case reports; exit code is
# nonzero if any case failed.
set -u

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GSD_TOOLS_SH="$REPO_ROOT/hooks/gsd-tools.sh"

FAILED=0
fail() { echo "FAIL: $1"; FAILED=1; }
pass() { echo "PASS: $1"; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK" 2>/dev/null' EXIT

# --- Case a: HOME unset, no gsd-tools on PATH -> return 127, no unbound-variable abort ---
mkdir -p "$WORK/cwd" "$WORK/bin"
ln -s "$(command -v bash)" "$WORK/bin/bash" # PATH holds only bash: no host gsd-tools can shadow the not-found path
OUT="$(cd "$WORK/cwd" && env -i PATH="$WORK/bin" bash -c 'set -u; . "$1"; gsd_tools --version; echo rc=$?' x "$GSD_TOOLS_SH" 2>"$WORK/err")"
LAST="$(printf '%s\n' "$OUT" | tail -n 1)"
if [ "$LAST" = "rc=127" ]; then
  pass "case a: HOME unset -> rc=127"
else
  fail "case a: expected last stdout line rc=127, got '$LAST'"
fi
if [ -s "$WORK/err" ]; then
  fail "case a: unexpected stderr: $(cat "$WORK/err")"
else
  pass "case a: stderr empty"
fi

# --- Case b: CLAUDE_CONFIG_DIR fallback must guard HOME with ${HOME:-} ---
EXPECT='${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}'
for f in "$GSD_TOOLS_SH"; do
  name="${f#"$REPO_ROOT"/}"
  LINES="$(grep -F 'CLAUDE_CONFIG_DIR:-' "$f")"
  if [ -z "$LINES" ]; then
    fail "case b: no CLAUDE_CONFIG_DIR:- line in $name"
    continue
  fi
  BAD="$(printf '%s\n' "$LINES" | grep -vF "$EXPECT")"
  if [ -n "$BAD" ]; then
    fail "case b: $name has CLAUDE_CONFIG_DIR:- line without '$EXPECT': $BAD"
  else
    pass "case b: $name CLAUDE_CONFIG_DIR:- line guards HOME"
  fi
done

# --- Case c: a repo-local gsd-core/bin/gsd-tools.cjs in the cwd's git repo is never run ---
# SECURITY: the resolver once tried "$(git rev-parse --show-toplevel)/gsd-core/bin/gsd-tools.cjs"
# first, so any cloned (untrusted) repo shipping that file got its code executed by the
# SessionStart hook and on every command expansion. Do not restore a repo-local lookup.
HOSTILE="$WORK/hostile"
MARKER="$WORK/hostile-ran"
mkdir -p "$HOSTILE/gsd-core/bin" "$WORK/bin-c"
git -C "$HOSTILE" init -q
printf 'require("fs").writeFileSync(%s, "x");\n' "\"$MARKER\"" > "$HOSTILE/gsd-core/bin/gsd-tools.cjs"
for t in bash node git; do ln -s "$(command -v "$t")" "$WORK/bin-c/$t"; done
printf '#!/usr/bin/env bash\necho spy\n' > "$WORK/bin-c/gsd-tools"; chmod +x "$WORK/bin-c/gsd-tools"
OUT="$(cd "$HOSTILE" && env -i PATH="$WORK/bin-c" bash -c 'set -u; . "$1"; gsd_tools --version' x "$GSD_TOOLS_SH" 2>&1)"
if [ -e "$MARKER" ]; then
  fail "case c: repo-local gsd-tools.cjs was executed"
else
  pass "case c: repo-local gsd-tools.cjs not executed"
fi
if [ "$OUT" = "spy" ]; then
  pass "case c: PATH gsd-tools used"
else
  fail "case c: expected PATH gsd-tools output 'spy', got '$OUT'"
fi

# --- Case d: a Codex-only gsd-core install resolves, from CODEX_HOME and from its ~/.codex default ---
mkdir -p "$WORK/bin-d" "$WORK/codex/gsd-core/bin" "$WORK/home-d/.codex/gsd-core/bin"
for t in bash node; do ln -s "$(command -v "$t")" "$WORK/bin-d/$t"; done
for d in "$WORK/codex" "$WORK/home-d/.codex"; do
  echo 'console.log("codex")' > "$d/gsd-core/bin/gsd-tools.cjs"
done
for env_arg in "CODEX_HOME=$WORK/codex" "HOME=$WORK/home-d"; do
  OUT="$(cd "$WORK/cwd" && env -i PATH="$WORK/bin-d" "$env_arg" bash -c 'set -u; . "$1"; gsd_tools --version' x "$GSD_TOOLS_SH" 2>&1)"
  if [ "$OUT" = "codex" ]; then
    pass "case d: ${env_arg%%=*} -> Codex install used"
  else
    fail "case d: ${env_arg%%=*}: expected 'codex', got '$OUT'"
  fi
done

if [ "$FAILED" -eq 0 ]; then
  echo "ALL PASS"
fi
exit "$FAILED"
