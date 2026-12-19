# ponytail-everywhere

Lazy-ladder discipline and proportionality checks across gsd's plan/execute/verify/ship lifecycle

## What it does

`ponytail-everywhere` is a [gsd-core](https://github.com/open-gsd/gsd-core) capability — an
installable overlay, not a fork — that injects advisory lazy-ladder discipline (YAGNI, reuse
before writing, stdlib/native before dependencies, shortest working diff) into the planner at
`plan:pre`, into the verifier at `execute:post` (landing site since gsd-core 1.23.0), and into the
external reviewers of `/gsd-review` and plan-review convergence at `review:pre`. It also declares the discipline for the executor at `execute:wave:pre`, but
gsd-core up to 1.25.0 has no executor landing site, so that fragment does not reach the executor
(open-gsd/gsd-core#7143, open; the earlier #4350 closed as superseded by #4740). It also prints the same ladder banner on
Claude Code's `SessionStart` and on
`gsd-planner`/`gsd-executor`/`gsd-code-reviewer`/`gsd-verifier` subagent start, so the discipline
reminder reaches a session whether or not a gsd phase is currently running.

Subagent banners go out as `hookSpecificOutput.additionalContext` JSON, the only form Claude Code
delivers to a subagent. Levels follow upstream: `lite` builds what was asked and names the smaller
option, `full` climbs the ladder, `ultra` also questions the request.

The executor receives the full upstream write-time rule set at every level: the
lazy-senior-developer stance, a user-breakage check, no unrequested abstraction or
"for later" code, deletion over addition, comments only for the why, edge-case-correct choice
between equal options, and one small test for non-trivial logic (none for trivial changes). It also
never skips or weakens a test to pass, and reproduces a bug in a failing test first where feasible.
All roles' floors also keep the calibration real hardware needs.

### With upstream ponytail

When [upstream ponytail](https://github.com/DietrichGebert/ponytail) is active (its
`.ponytail-active` mode flag exists), it already injects the ladder, so the banner stays silent for
the planner, executor and session. The verifier keeps only the collaborator contract below. The two
use separate config: this plugin reads `ponytail.*` from `.planning/config.json`; upstream reads
`PONYTAIL_DEFAULT_MODE` and `~/.config/ponytail/config.json`. The flag is written at upstream's
`SessionStart`, so the first session after enabling it may show both banners once.

### Claude collaborator review guidance

Claude-only `SubagentStart` routing sends `gsd-code-reviewer` and `gsd-verifier` through the existing
verifier role. Malformed or missing collaborator output must be detected and reported, never silently
accepted as a passing result. Format, style, and quality failures are non-blocking only when safe
continuation preserves artifact integrity and all external contracts.

- When evidenced, required findings: unhandled edge cases, ignored return values, swallowed errors, invalid boundary
  inputs, lazy structure, plan-transcription code, and tests skipped or weakened to pass.
- Suggestions: evidence-backed performance, testing, intent, and minor-style concerns, unless an
  independent non-waivable condition applies.
- Non-waivable blockers: security, trust-boundary, data-loss, race, accessibility, source/document divergence,
  constructor-divergence, ASVS, and TDD.

Severity mapping to upstream `/ponytail-review`: blockers and required findings are *Must fix*,
suggestions are *Should fix*, minor-style concerns are *Nice to have*.

Runtime-neutral reach is partial. gsd-core 1.23.0 or later delivers the verifier fragment at
`execute:post`. There is no executor landing site, so the `SubagentStart` hooks above remain the only
execute-time delivery. gsd-core 1.25.0 or later delivers the reviewer fragment at `review:pre`. Upstream: open-gsd/gsd-core#7143 (open), after open-gsd/gsd-core#4350 closed as superseded by #4740; the evidence
and its regression test are in
[issue #3](https://github.com/davdittrich/ponytail-everywhere/issues/3).

## Pre-expansion proportionality

Claude Code checks proportionality before expanding these five commands:

- `gsd-new-project`
- `gsd-new-milestone`
- `gsd-manager`
- `gsd-mvp-phase`
- `gsd-discuss-phase`

The hook recommends one route based on observable scope:

| Route | Use when |
|---|---|
| `direct` | Read-only review, explanation, diagnosis, or one action needing no durable plan |
| `quick` | A bounded, atomic implementation fix |
| `phase` | A coherent multi-step capability in the existing project or milestone |
| `milestone` | A new project direction or coordinated set of phases with roadmap impact |

A positive mismatch exists only when the recommended route is narrower than the submitted
command. A milestone recommendation and insufficient evidence are never positive mismatches.

`ponytail.enforcement` controls the result and defaults to `warn`:

| Mode | Positive mismatch | Proportionate or broader work |
|---|---|---|
| `advisory` | Allow with route guidance | Allow silently |
| `warn` | Stop expansion and require an explicit direct, quick, phase, or milestone resubmission | Allow silently |
| `block` | Stop expansion; resubmit the same command with `[ponytail:milestone]` to override once | Allow silently |

The marker applies only to the submission containing it; it creates no persistent approval.
Classification uses conservative local rules first. Only ambiguous requests invoke Claude in
print mode. Recognized GitHub issue, pull request, review, and issue-comment URLs may be read with
`gh api --method GET`; each lookup has a three-second timeout and only bounded evidence reaches
the classifier. Missing tools, timeouts, errors, invalid output, and low-confidence results fail
open with advisory context rather than blocking work. `ponytail.enabled=false` makes the hook
silent before classification or lookup.

The decision creates no planning, audit, approval, cache, or recommendation-history artifacts.
This pre-command interception currently applies only to Claude Code, which consumes the plugin's
`UserPromptExpansion` hook. Codex does not consume that Claude plugin hook and does not receive
this interception from this repository.

## Requirements

- Bash (POSIX shell)
- gsd-core >= 1.25.0

## Install

```bash
# Claude Code
claude plugin marketplace add davdittrich/gsd-beads
claude plugin install ponytail-everywhere@gsd-beads -y

# Codex
codex plugin marketplace add davdittrich/gsd-beads --json
codex plugin add ponytail-everywhere@gsd-beads --json
```

The marketplace stays hosted at `davdittrich/gsd-beads` even though this plugin lives in its own
repo — the marketplace entry just points here.

### Quick planner dispatch

`/gsd-quick`, `/gsd-quick --validate`, and `/gsd-quick --full` dispatch the
capability's `plan:pre` -> `planner` contribution natively as of gsd-core
[v1.13.0](https://github.com/open-gsd/gsd-core/releases/tag/v1.13.0)
(commit `b848b23`, [open-gsd/gsd-core#3934](https://github.com/open-gsd/gsd-core/pull/3934)
closing [open-gsd/gsd-core#3778](https://github.com/open-gsd/gsd-core/issues/3778)).
No per-project wiring is required beyond installing the capability and
`ponytail.enabled` (default `true`); disabled, runtime-incompatible, or
absent contributions inject nothing.

**Migrating to 0.9.0 (bundle at the repo root):** `capability.json` and `fragments/` moved from
`.gsd/capabilities/ponytail/` to the repository root so `gsd capability install <git url>` works.
Plugin users re-grant automatically at the next `SessionStart`. A project-scope consent recorded
for the old path goes stale: re-run `gsd-tools capability install /path/to/ponytail-everywhere --scope project --yes`.

**Migrating from the interim bridge (< 0.7.0):** drop the
`skills/quick-planner` entry from your project's
`.planning/config.json` `agent_skills.gsd-planner` array — keep every other
entry in its existing order.

- **Plugin users** (installed via `claude plugin install` / `codex plugin add`):
  no further action — the `SessionStart` hook re-installs the capability at
  global scope on the next session and picks up `engines.gsd` `>=1.25.0`
  automatically.
- **Direct project-scope capability installs** (`gsd-tools capability install
  ... --scope project`, outside the plugin flow): re-run
  `gsd-tools capability install /path/to/ponytail-everywhere --scope project --yes`
  to refresh the stale pre-0.7.0 consent hash and pick up the new floor.

Either way, projects running gsd-core `<1.25.0` must upgrade gsd-core first.
`engines.gsd` is checked at install time. On a host older than 1.25.0, gsd-core
refuses the install or upgrade before it updates the ledger: an installed earlier
bundle and its consent stay intact (a staging copy may still be written). Whether
that bundle's contributions are active still depends on the load-time checks, such
as its own `engines.gsd` range and the consent hash. A project with no earlier
bundle gets none. The `SessionStart`/`SubagentStart` ladder banners are unaffected:
they read `ponytail.enabled`/`ponytail.level` directly from project config
and do not depend on capability install succeeding. The capability no longer
declares a fallback delivery path for pre-1.25.0 hosts. The floor is 1.25.0 because earlier hosts
render `review:pre` without the workstream (1.24.0) or not at all.

The active planner contribution applies the same scope rule in standard and Quick planning: historical context may guide discovery but cannot authorize concrete mutable targets without a current task-relevant observation. Explicit user-fixed and immutable scope stays concrete; unobserved mutable scope stays conditional and observes first; drift-prone plan-time evidence uses one concrete read-only task-local `<precondition>` immediately before mutation. Facts produced by the task and ordering already expressed by `depends_on` do not gain redundant preconditions.

### Plan-review proportionality

The capability also declares one schema-valid `plan:pre` contribution for the `checker` role. It asks plan review to prove only genuinely distinct behavior: compare identical mechanism bytes statically, execute one representative for identical argv and control flow, and execute once per distinct argv or control path. `ponytail.enforcement` maps to checker `info` (`advisory`), `warning` (`warn`), or `blocker` (`block`) findings; each finding names the violated property and evidence, while any `fix_hint` is non-binding.

This declaration does not currently inject into automatic checker runs because gsd-core has no generic checker-contribution dispatcher. [open-gsd/gsd-core#3771](https://github.com/open-gsd/gsd-core/issues/3771) addresses non-binding remediation revision conflicts, not checker-contribution dispatch. After any capability-bundle edit, re-consent (project-scope consent hashes the whole source directory, `.git` included, so install from a clean export) with `gsd-tools capability install /path/to/ponytail-everywhere --scope project --yes`; project-scope consent hashes the entire bundle.

## Uninstall

```bash
claude plugin uninstall ponytail-everywhere -y
codex plugin remove ponytail-everywhere@gsd-beads --json
```

## Caveats

- **Lifecycle reminders remain advisory.** All lifecycle contributions declare
  `onError: skip`; only the Claude Code pre-expansion check can block, according to
  `ponytail.enforcement`.
- **Three config keys**, read from a project's `.planning/config.json`: `ponytail.enabled`
  (boolean, default `true`), `ponytail.level` (`lite` | `full` | `ultra`, default `full`), and
  `ponytail.enforcement` (`advisory` | `warn` | `block`, default `warn`).
- **The `SessionStart` hook re-grants the capability bundle at user scope on every session
  start**, and exits silently when the bundle is unchanged. Change detection hashes each bundle
  file separately, so bytes moved between files count as a change. If staging the bundle fails, the
  hook reports it on stderr, installs nothing, and retries next session. The install is bounded
  (60 s); a timeout, or bundle bytes that change while it runs, records nothing and retries next
  session, and a deleted global mirror is repaired. With no `HOME` or
  `GSD_HOME` it exits quietly. Subagent starts skip the re-grant. Run from a git checkout that
  tracks the bundle, it refuses (stderr message, no install, retried next session) when the bundle
  has uncommitted, untracked or ignored files, a symlink, a file selected by a git `filter`
  attribute (a clean filter can hide an edit from `git status`), or a `HEAD` that is not an ancestor of
  the local `origin/HEAD` or `origin/main`; a plugin-cache copy outside any repository installs
  normally.
- **Installing through the marketplace copies the cloned repo into the runtime's local plugin
  cache** under `~/.claude/plugins/cache/` for Claude Code or `~/.codex/plugins/cache/` for Codex.
  This repo does not control either runtime's cache layout.

## License

MIT — see [LICENSE](LICENSE).

## gsd-core

`ponytail-everywhere` is a capability for [gsd-core](https://github.com/open-gsd/gsd-core).
