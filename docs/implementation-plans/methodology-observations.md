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
