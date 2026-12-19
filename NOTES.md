# ponytail capability — what actually reaches an agent

This capability declares five `contributions[]` entries: two at `plan:pre` (`planner`, `checker`),
one at `execute:wave:pre` (`executor`), one at `execute:post` (`verifier`) and one at `review:pre`
(`reviewer`). The planner, verifier and reviewer entries reach their agents. The checker entry has no
dispatcher and the executor entry has no landing site.

**Point correction (discovered at install time, not by RESEARCH.md):** the third entry was
originally authored at `verify:pre` with `into: "verifier"`. `capability install` rejected it:
gsd-core's generated Loop Host Contract (`bin/lib/loop-host-contract.cjs`) restricts `verify:pre`/
`verify:post`'s valid `contribution.into` values to `["orchestrator"]` only — the `"verifier"`
agent role is contractually valid solely within the `execute` step's points
(`execute:pre`/`execute:wave:pre`/`execute:wave:post`/`execute:post`, agentRoles
`["executor", "verifier"]`), never within the `verify` step's own points. The entry was relocated
to `execute:wave:post`, and later to `execute:post` (below). The first move (post-wave, pairing naturally with `execute:wave:pre`'s pre-wave executor
reminder) with `into: "verifier"` preserved, rather than keeping the point and changing `into` to
`"orchestrator"` — the latter would satisfy validation but defeat D-05's role-matched intent, since
the fragment's whole purpose is to speak to "the verifier," not a second generic orchestrator
reminder. `capability-validator.cjs`'s only contract check for `contributions[]` is
`contrib.into ∈ POINT_TO_CONTRACT.get(contrib.point).agentRoles`; no other structural constraint was
violated.

## Functional today

`plan:pre` → `into: "planner"` has a landing site on every supported gsd-core — `plan-phase.md`, and, as of v1.13.0, `quick.md`
Step 5. When `ponytail.enabled` resolves true, `fragments/planner-ladder.md` is read and injected
verbatim into the `gsd-planner` subagent's own prompt, along with the resolved `ponytail.level`
value via `configValues`.

Quick planning dispatches the same contribution natively as of gsd-core
v1.13.0 (commit `b848b23`, open-gsd/gsd-core#3934 closing #3778): `quick.md`
Step 5 reads `render-hooks plan:pre --raw` and injects each active
`into == "planner"` fragment verbatim into the Quick planner prompt, applying
equally to standard, validate, and full Quick modes. The interim
project-scoped `skills/quick-planner` bridge (#2) was removed in #5 once this
landed; `engines.gsd` gated on `>=1.13.0` for it.

Both standard and Quick planner delivery use the same current-evidence rule: historical context may guide discovery but cannot authorize concrete mutable targets without a current task-relevant observation. Explicit user-fixed and immutable scope stays concrete; unobserved mutable scope stays conditional and observes first; drift-prone plan-time evidence uses one concrete read-only task-local `<precondition>` immediately before mutation. Facts produced by the task and ordering already expressed by `depends_on` do not gain redundant preconditions.

## Plan-review checker declaration

`plan:pre` → `into: "checker"` resolves `fragments/checker-proportionality.md` verbatim with
`ponytail.enforcement`. The declaration is schema-valid in gsd-core 1.11.0 but remains declarative because gsd-core has no generic automatic checker-contribution dispatcher. [open-gsd/gsd-core#3771](https://github.com/open-gsd/gsd-core/issues/3771) addresses non-binding remediation revision conflicts, not that dispatch. Do not claim present checker delivery, patch gsd-core, or add a local
bridge: this capability owns only the declarative contribution.

The fragment keeps verification proportional: equal mechanism bytes, argv, and control path get
static identity proof plus one execution; a behavior-selecting argv or control-path difference gets
one execution per distinct behavior. Findings require property and evidence, and `fix_hint` text is
explicitly non-binding so it cannot reduce product scope. Re-consent after this bundle change before
relying on its project-scope contribution.

## Reach at the execute points

`execute:wave:pre` → `into: "executor"` and `execute:post` → `into: "verifier"` are schema-valid,
and `gsd_run loop render-hooks <point> --raw` returns both in `activeHooks`.

**Verifier: delivered from gsd-core 1.23.0.** `execute-phase/steps/verify-phase-goal.md` reads the
`into === "verifier"` contributions at `execute:post` and appends them to the `gsd-verifier` prompt
(open-gsd/gsd-core#5984). Older hosts read no verifier contribution, so the fragment reaches nothing
there. The entry sat at `execute:wave:post` up to 0.10.0, where no host ever delivered it.

**Executor: there is no executor landing site up to gsd-core 1.25.0.** The orchestrator is told to
inject every `kind == "contribution"` fragment, but the executor `Agent(prompt=...)` template has no
contribution block. Do not describe this contribution as functional. Keep it declared: it activates
with no change here once a landing site exists.

`tests/test-execute-contributions.sh` pins both states and fails when either changes. Re-verify reach
and update this section and the README in whatever change makes it fail.

Upstream: open-gsd/gsd-core#7143 (open). The earlier open-gsd/gsd-core#4350 closed as superseded by #4740, which
clarifies the role partition and adds no executor landing site.

`engines.gsd` is `>=1.25.0`, set by the reviewer entry: `review.md` appends `into: "reviewer"`
fragments to the one prompt file every external lane reads (open-gsd/gsd-core#3997), and 1.25.0 is the
first release that renders `review:pre` for the workstream that `.planning/active-workstream` or
`GSD_WORKSTREAM` names. An explicit `--ws <name>` does not reach it: the `review.md` fence that renders
`review:pre` reads `GSD_WS`, which only an earlier fence sets (open-gsd/gsd-core#7109 forwarded it
without parsing it there; open-gsd/gsd-core#7292).

`gsd_run loop render-hooks verify:pre --raw` returns zero `ponytail` entries, and always will under
this design — `verify:pre`'s only legal `contribution.into` value is `"orchestrator"` (see the Point
correction above), which this capability does not target.

Actual execute-time and verify-time reach in this repo comes from a different mechanism entirely:
the sibling `ponytail-everywhere` Claude Code plugin's role-matched `SubagentStart` hooks (Plan 01),
which fire directly on `gsd-executor` and `gsd-verifier` subagent spawn regardless of what any
`capability.json` `contributions[]` entry declares.

What reaches the executor on that path is the full upstream write-time checklist (gh-13): stance,
user-breakage check, no unrequested abstraction, deletion over addition, why-only comments,
edge-case tie-break, test rule with trivial exemption, plus the shared hardware-calibration floor.
`tests/test-session-start.sh` (gh-13 cases) pin the hook text, the fragment and a word budget.

## Why no gsd-core patch (D-01)

`.gsd/capabilities/beads/GSD-CORE-PATCH.md` records this repo's one precedent for patching a
machine-local gsd-core workflow file to add missing generic dispatch (`ship:pre` gate dispatch). That
patch is deliberately not repeated here: D-01 scopes this capability to the one lifecycle point that
already has real generic contribution dispatch, and the `ponytail-everywhere` plugin's hooks cover
the remaining reach without touching gsd-core at all. Patching `plan-phase.md`/`execute-plan.md` to
add contribution dispatch at more points is out of scope for this phase.

## Toggle-testing gotcha: `--cwd` mirror alone is not enough (discovered at Task 3)

`gsd-tools`'s project-scope consent (`#1459`) binds to the *realpath of the project root*, not
just to the capability bundle's content hash. A `mktemp -d` mirror directory symlinked back to
this repo's `.gsd`/`.gsd-capabilities.json`/`.git` — even with a real, unmodified copy of
`.planning/config.json` — resolves to a **different** realpath than this repo's own root, so
`gsd_tools loop render-hooks <point> --raw --cwd <mirror>` reports `ponytail` as
`"discovered — no user consent record (inactive)"` even though the real root shows it active.
Testing the `ponytail.enabled` toggle against such a mirror therefore requires granting a
*separate* consent record for the mirror's own realpath — done here via the `GSD_HOME` env var
(an existing, already-documented gsd-tools override, not new infrastructure), pointed at a second
`mktemp -d` scratch directory so the record never touches the real `$HOME/.claude` consent store:
`GSD_HOME=<scratch> gsd_tools capability install . --scope project
--yes --cwd <mirror>`, then `GSD_HOME=<scratch> gsd_tools loop render-hooks ... --cwd <mirror>`
for both the baseline and `ponytail.enabled: false` checks. Both scratch directories are removed
on exit; nothing under `$HOME/.claude` or this repo's `.planning/config.json` is touched.

## Re-consent after any edit

Project-scope consent (`capability install . --scope project --yes`) is a
whole-bundle content hash over every file under the repository root. Editing any file here
— including this one — silently deactivates the capability until `capability install` is re-run.
