# Sourced by the reach tests after they define fail: sets GSD_ROOT, the installed gsd-core tree.
. "$(dirname "${BASH_SOURCE[0]}")/../hooks/gsd-tools.sh"
STATUS=0; gsd_tools >/dev/null 2>&1 || STATUS=$?
[ "$STATUS" -ne 127 ] || fail "gsd-tools 1.25.0 or later is required"
GSD_ENTRY="${_GSD_TOOLS_ARGS[1]:-$(command -v gsd-tools)}"
# `readlink -f` is GNU; these suites already assume GNU coreutils, and CI runs ubuntu-latest.
# Both shipped layouts put workflows next to bin/ under one gsd-core root:
# npm `package/gsd-core/{bin,workflows}` and the Codex install `<home>/gsd-core/{bin,workflows}`.
GSD_ROOT="$(dirname "$(dirname "$(readlink -f "$GSD_ENTRY")")")"
