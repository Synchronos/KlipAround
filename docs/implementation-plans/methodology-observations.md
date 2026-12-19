# Planning methodology observations

This record captures observations from planning-methodology pilots for later
review. It is not a feature plan, a quality-gate verdict, or an instruction to
change the methodology.

## Compression pilot — 2026-12-04 UTC

- The implementation skill expects a separate full feature specification and
  constitution, whereas this pilot uses the authoritative single plan and
  contributor guidance. The generated requirements-only snapshot is not a
  full specification; no constitution or quality-gate verdict was fabricated.
  **Addressed in guidance:** The [planning guide](README.md) calls for checking
  workflow inputs and their authority before use. External workflow
  compatibility and quality-gate execution remain unverified.
- An independent legacy-provenance agent returned source/tag and installed
  module evidence but correctly left publication identity and transfer testing
  unproven. A Gallery download and separate tests were needed to establish
  those facts.
  **Addressed in guidance and evidence:** The [planning guide](README.md)
  separates identity, loaded artifacts, and behavior; the
  [compression plan](compression/plan.md) records each kind of evidence.
- A Pester `FullName` filter containing a parameterized case value selected
  zero tests despite exit code 0. Check selected test counts as well as exit
  codes.
  **Addressed for this workstream:** The
  [compatibility runner](../../Build/Invoke-KlipAroundTests.ps1) rejects empty
  runs and requires all four legacy cases in strict mode. The planning guide
  also calls for named cases and outcomes, not exit codes alone.

## Follow-up — 2026-12-09 UTC

- Review the actual merged PR and its base, not just a nearby commit range.
  When integrating it with uncommitted work, compare the tracked diff before
  and after the merge and account for untracked files; nonoverlapping paths
  alone do not prove the work survived.
  **Addressed in guidance:** The [contributor guide](../../CONTRIBUTING.md)
  describes the integration check; it is not automated.
- Snapshot hashes identify the original plan bytes, not the generated plan
  copy, which adds a notice and mapping table. Compare the hash with the
  original source, account for line-ending conversion, and record review scope
  separately from quality-gate results.
  **Addressed in guidance:** The [snapshot lifecycle](README.md#snapshot-lifecycle-and-archive)
  describes these checks. No automatic snapshot-status checker was added.
- Treat feasibility checks as gates when a design depends on runtime behavior.
  The GZip and raw DEFLATE probes showed that decoded output and checksums
  alone do not establish a complete stream; the dependent decoder remains
  blocked until a strict approach is tested on both runtime families.
  **Addressed in process, not in implementation:** The planning guide and
  compression plan record the gate and dependency. The GZip proposal was
  later rejected; strict Zstandard feasibility remains open under
  [ADR 0021](../decisions/0021-evaluate-compression-algorithms.md).
- Test success needs evidence of the required cases, not just an exit code.
  The compatibility runner requires each legacy pairing to pass and verifies
  the package identity. Filtered runs, skipped cases, and simulated transport
  do not establish full-suite or native-transport coverage.
  **Addressed in guidance and the compatibility runner:** The planning guide,
  contributor guide, and compression plan distinguish required case results
  from skips and simulated-only evidence.
- When reconstructing historical decisions, distinguish evidence from
  inference. Use traceable dates and source-backed or confirmed rationale,
  leave uncertain details unset, and document later changes without silently
  rewriting the original decision.
  **Addressed in agent guidance:** [AGENTS.md](../../AGENTS.md) records this
  instruction under documentation obligations.
- A provider refused a model continuation during the compression evaluation.
  The session recorded the refusal but not the complete request sent to the
  provider, so its specific trigger could not be established.
  **Addressed in agent guidance:** [AGENTS.md](../../AGENTS.md) calls for
  evaluation-step intent and outcome records and refusal details when
  available. These records cannot guarantee capture of the complete
  host-assembled request or definitive attribution.

The [compression plan](compression/plan.md) retains the implementation and
validation evidence. Earlier immutable snapshots may contain observations that
were subsequently moved here; they remain historical.

## Follow-up — 2026-12-18 UTC

- Planning tools have different artifact contracts. The external planning
  quality gate expected a separate full specification and constitution, along
  with traceability and testing-strategy details. It was not run while those
  inputs remained unresolved, so no quality-gate result was established. The
  missing constitution was one input gap, not the only one. The implementation
  workflow also lists a constitution among its required artifacts. In
  contrast, this repository's [plan guide](README.md) does not require a
  separate constitution, and the snapshot generator's `--constitution`
  argument is optional; copying a file does not ratify it.
- The demonstrated cost was workflow friction and inability to claim the
  external gate result, not a confirmed implementation defect. The active
  plan and contributor guidance retained the project constraints, while the
  separate draft constitution had been consolidated during the planning-style
  pilot ([ADR 0019](../decisions/0019-select-implementation-planning-style.md)).
- Before invoking an external planning or implementation workflow, inspect its
  actual input contract and distinguish required artifacts from optional
  snapshots. If a consumer requires a constitution, first check whether it
  accepts referenced authoritative documents or requires explicit principles
  and other standalone inputs. A thin adapter may reduce duplication, but it
  must not be presented as a quality-gate pass or as sufficient by itself.
  External compatibility remains unverified; adding a constitution alone
  would not satisfy the gate's separate specification and testing-strategy
  requirements.
- During native-clipboard test planning, blockers were not initially explained
  together with what they prevented, whether the requested approval would
  resolve them, and the available alternatives. This caused avoidable
  back-and-forth, not a confirmed implementation defect. Operator consent and
  environment isolation are separate prerequisites; approval alone does not
  establish that a native test environment is safe or ready.
  **Addressed in agent guidance:** [AGENTS.md](../../AGENTS.md#execution-blockers)
  now requires listing blockers, their effects, whether the requested decision
  resolves them, and alternatives with limits. Its
  [clipboard guidance](../../AGENTS.md#clipboard-operations) distinguishes
  the environment-specific cases.

The [compression plan](compression/plan.md) remains authoritative for this
workstream's requirements, decisions, and evidence. This observation does not
change the repository's planning format or establish a ratified
repository-wide constitution.

## Follow-up — 2026-12-19 UTC

- During compression work, completed changes accumulated without timely
  commits despite repeated operator reminders. The assistant eventually
  committed the Core 3.1 raw-only fallback separately, leaving earlier
  workstream changes uncommitted. It then incorrectly stated that the
  instructions lacked a commit cadence, although the session guidance already
  specified one. Separating pre-existing changes was necessary, but was not a
  reason to silently defer completed task-owned work.
  **Addressed in repository guidance:** [AGENTS.md](../../AGENTS.md#commit-cadence)
  now requires incremental commits of validated units on non-main branches,
  explicit reporting of blockers and remaining task-owned changes, and
  preservation of unrelated work. Existing authorization and validation
  requirements still apply. The guidance is not an automated enforcement
  mechanism and does not resolve the earlier uncommitted work by itself.
