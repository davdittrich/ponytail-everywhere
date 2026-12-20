gsd_tools() {
  if [ -z "${_GSD_TOOLS_ARGS_SET+x}" ]; then
    _GSD_TOOLS_ARGS_SET=1
    # Never resolve from the cwd's git repo: a cloned repo's gsd-core/bin/gsd-tools.cjs is
    # untrusted code and must not run on SessionStart or command expansion.
    if command -v gsd-tools >/dev/null 2>&1; then
      _GSD_TOOLS_ARGS=(gsd-tools)
    else
      _GSD_TOOLS_ARGS=()
      local _gsd_home
      # Runtime homes, as in gsd-core's workflow preamble.
      for _gsd_home in "${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}" "${CODEX_HOME:-${HOME:-}/.codex}"; do
        [ -f "$_gsd_home/gsd-core/bin/gsd-tools.cjs" ] || continue
        _GSD_TOOLS_ARGS=(node "$_gsd_home/gsd-core/bin/gsd-tools.cjs")
        break
      done
    fi
  fi
  [ "${#_GSD_TOOLS_ARGS[@]}" -gt 0 ] || return 127
  "${_GSD_TOOLS_ARGS[@]}" "$@"
}
[ "${BASH_SOURCE[0]:-}" != "$0" ] || gsd_tools "$@"
