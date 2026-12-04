---
status: proposed
date: 2026-12-03
---

# Select an implementation planning style

## Context and Problem Statement

KlipAround has used individual Markdown implementation plans as working
documents for scope, phased changes, acceptance criteria, deviations, and
validation evidence. See the archived
[protocol remediation plan](../implementation-plans/archive/protocol-injection-remediation-plan.md)
and [test coverage plan](../implementation-plans/archive/test-coverage-improvement-plan.md).

The initial compression planning artifacts followed an AI planning workflow:
a separate numbered specification, an unratified task-scoped constitution,
a plan with numbered tasks, and YAML checkpoints mapping requirements to plan
items and tasks. Their useful content was consolidated into the working plan,
and the superseded artifacts were removed.

The [compression plan](../implementation-plans/compression/plan.md) now pilots
a [single-document format](../implementation-plans/README.md) with numbered
requirements and task references, combining a working plan with lightweight
traceability. An optional generator produces dated mapping and checkpoint
snapshots beside the plan without changing it. It uses Python with Markdown and
YAML libraries; this planning tool is separate from the PowerShell module.

Which style should be used for future implementation work, and when is the
extra structure worthwhile? This decision concerns planning artifacts, not
the module's runtime, protocol design, tests, or ADR format.

## Decision Drivers

* Keep plans readable and easy for maintainers to update during development.
* Preserve clear scope, dependencies, acceptance criteria, deviations, and
  evidence of validation and remaining gaps.
* Identify missing requirements and tasks when traceability is important.
* Support AI-assisted work without requiring a particular assistant or skill.
* Avoid duplicated information, stale status, and unnecessary maintenance.
* Apply appropriate rigor to the size, risk, and coordination needs of the work.

## Considered Options

* **Single working Markdown plan**: Keep scope, phased tasks, acceptance
  criteria, status, deviations, and validation evidence in one plan.
* **Single Markdown plan with lightweight traceability**: Add stable
  requirement and task IDs with inline references to the working plan.
* **Structured traceability artifacts**: Use a separate numbered specification
  and task-scoped principles, an implementation plan with mapped task IDs, and
  machine-readable requirement-to-plan and plan-to-task checkpoints.

These are styles, not mutually exclusive capabilities. A single plan can
include requirement IDs or a mapping table when useful; a structured plan can
also record implementation evidence and deviations.

## Decision Outcome

**Proposed, not yet accepted:** Use a single working Markdown plan with stable
requirement and task IDs by default, consistent with the existing plans while
making references explicit. Add separate machine-readable checkpoints only
when a specific project or coordination need justifies them. Use the optional
generator on demand rather than maintaining duplicate mappings by hand. The
[format and template](../implementation-plans/README.md) and generator are
being tested on compression before deciding whether to adopt the convention
more broadly.

The proposed default is based on the repository's existing practice and the
current absence of a repository-integrated consumer for the checkpoints, not
on a claim that structured traceability cannot be useful. Maintainer approval
is needed before adopting the pilot as a repository-wide convention.

### Consequences

* Good, because the default keeps the plan and evolving evidence together.
* Good, because structured artifacts remain available for work needing
  explicit traceability across many requirements, teams, or review gates.
* Bad, because generated ID coverage cannot prove semantic coverage or
  implementation; external planning tools may require additional inputs.
* Bad, because using the generator requires Python and its planning-only
  dependencies; other generated artifacts still need agreed authority and
  validation.

### Confirmation

Review the compression pilot for usability and coverage. If accepted, review
new plans for scope, phased work, acceptance and validation
criteria, and a place to record evidence and deviations. When structured
checkpoints are selected, identify their owner, authoritative source, update
trigger, and validation method before relying on them. Reviewers must check
the underlying requirement and task content, not just coverage counts.

The generator is run explicitly, not by CI. It rejects malformed requirement
items and excludes withdrawn work from active mappings, while retaining it in
the copied plan. It emits checkpoints marked as not yet validated and a derived
requirements-only specification. A full external quality gate still needs an
applicable constitution and may require additional specification and testing
details. Retained snapshots record source hashes, generation time, and pending
review; completed feature folders and snapshots move together to the archive.
Snapshots and archived plans are historical context, not current instructions.
Generated snapshots are not automatically synchronized. Neither ID
coverage nor a `passed` field proves implementation, test success, or ongoing
synchronization.

## Pros and Cons of the Options

### Single working Markdown plan

* Good, because it matches the existing plans and keeps status and validation
  evidence near the work they describe.
* Good, because there are fewer files and duplicated mappings to maintain.
* Good, because both people and AI assistants can read and use it without
  specialized tooling.
* Bad, because coverage and task dependencies may be less explicit unless the
  author adds suitable identifiers or a mapping table.
* Bad, because checking a large set of requirements against tasks may be more
  manual and omissions may be harder to detect.

Best suited to focused work with one maintainable plan and a manageable set of
requirements. Include explicit mappings in the same document if their benefit
outweighs the extra upkeep.

### Single Markdown plan with lightweight traceability

* Good, because requirement IDs and inline task references support search and
  review while keeping the plan and evidence in one file.
* Good, because people and AI assistants can follow the same stable references.
* Bad, because authors still need to keep references current and check their
  meaning; the generator validates structure, not semantics.
* Bad, because numbered requirements and references add some overhead compared
  with an informal working plan and do not replace tool-specific checkpoints.

Best suited to work where explicit traceability helps but a separate
machine-readable artifact or audit workflow is not needed.

### Structured traceability artifacts

* Good, because stable IDs and mappings make it easier to follow a requirement
  through plan items and tasks, including across multiple contributors.
* Good, because machine-readable checkpoints can support repeatable checks
  when a maintained validator and workflow actually consume them.
* Bad, because specs, principles, plan, tasks, and checkpoints can repeat
  information and drift unless changes are propagated consistently.
* Bad, because YAML syntax and a 100% mapping count do not establish that the
  requirements are complete, the mappings are meaningful, or tests passed.
* Bad, because a tool-specific workflow introduces training, maintenance, and
  tool-availability costs without automatically integrating with CI.

Best suited to larger or higher-risk work with a concrete need for
requirement-level auditability or coordinated handoffs. Before using it,
agree on the authoritative artifacts, who updates them, how checks run, and
what evidence the checks do and do not establish.

## More Information

The compression pilot consolidates the useful requirements, feasibility gates,
tasks, and validation strategy into its working plan. If structured checkpoints
are used in future, establish an owner and a repeatable validation process
before treating them as a quality gate.

Revisit the choice if future work needs formal requirement traceability,
multiple independent teams, external audit evidence, or an adopted validator
that materially changes the cost and benefit of maintaining mappings.
