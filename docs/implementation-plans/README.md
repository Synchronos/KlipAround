# Implementation Plan Format and Usage

This specification defines a lightweight Markdown format for new KlipAround
implementation plans. It is being piloted with the
[compression plan](compression/plan.md); the broader planning-style decision
remains [proposed](../decisions/0019-select-implementation-planning-style.md).
Existing archived plans do not need to be rewritten.

## Purpose and authority

A plan is a working document for people and AI assistants: it states what must
be achieved, the work needed, and the evidence and gaps as implementation
progresses. The plan is the authoritative source for its requirements, tasks,
status, and validation evidence. It does not replace the protocol reference,
architecture, ADRs, or contributor instructions.

Use the [template](plan-template.md) to create a plan in this directory.
A single file is the default; a named subdirectory is appropriate when related
artifacts are needed. Separate specifications, constitutions, mapping tables,
or YAML checkpoints are not required. Create them only for a stated need;
identify their owner, source of truth, and update/validation method. Generated
or supplementary files must not silently override the plan.

## Required sections

Use the following headings in order. Additional sections and phase subheadings
are welcome when they improve clarity; omit template instructions and
irrelevant placeholders in the completed plan.

1. **Purpose**: Outcome and current overall status.
2. **Scope**: In-scope and out-of-scope work, affected files or components,
   constraints, and links to relevant designs.
3. **Requirements**: Concise, testable statements with stable IDs.
4. **Change plan**: Dependency-ordered phases with their goals, status,
   dependencies, tasks, and phase acceptance criteria.
5. **Validation and evidence**: Planned checks, environments and safety
   constraints, followed by actual results, skips, limitations, and evidence
   locations as they become available.
6. **Decisions, deviations, and open items**: Decisions still needed, changes
   from the original plan, reasons, and unresolved blockers; record `None`
   where applicable.

The requirements and acceptance criteria must describe observable outcomes.
Use references to existing architecture and protocol decisions instead of
duplicating them; include the implementation detail needed to execute the
tasks safely. A plan may also include concrete acceptance or evidence under
each phase rather than repeating it in a second place.

## Traceability conventions

* Define each requirement on a list item beginning `- **REQ-001**:`.
  Use at least three digits, assign unique IDs sequentially at creation, and
  retain IDs when editing; never reuse an ID for a different requirement.
* Give each phase a heading like `### Phase 1: Name` and each plan item a
  unique heading like `**1.1 - Name**` within its matching phase.
* Define each task immediately under its plan item using a checklist line like
  `- [ ] T001 [REQ-001, REQ-002] [Plan:1.1] Description`. Use at least three
  digits, unique stable task IDs, and at least one comma-separated requirement
  ID. The plan-item reference must match the preceding plan item. A task may
  cover several requirements, and a requirement may have several tasks.
* Additional task labels may follow the `[Plan:1.1]` reference. Indented
  continuation lines may provide detail. A checked box
  (`[x]`) means the task is complete; describe blocked or deferred work in
  phase status and open items, not as completed work.
* Every active requirement must have at least one relevant task, and every
  task must refer to defined requirements. A reference records intent, not proof
  of implementation or verification. Review the content and acceptance
  criteria, not merely ID coverage.
* If a requirement or task is withdrawn, retain its ID and begin its
  description with `[Withdrawn]` and a reason. For a task, put the marker
  immediately after `[Plan:1.1]`, before any other labels. Exclude withdrawn
  requirements from active coverage checks.
  Do not remove historical task references to a withdrawn requirement without
  recording why. Avoid renumbering existing IDs.

## How to use and maintain a plan

1. Copy the template, fill in scope and testable requirements, and order the
   phases by actual dependencies. Name relevant paths and make tasks actionable.
2. Review that each active requirement has appropriate implementation and
   verification work, and that each task's references are meaningful. Record
   feasibility gates and decisions that block implementation.
3. During execution, update task checkboxes and phase status in the same change
   as the work where practical. Record deviations and new decisions rather than
   rewriting history. Do not mark a task complete when a required check is
   skipped or blocked.
4. Record commands, runtime/environment, outcomes, skips, and limitations
   appropriate to the work. Distinguish planned checks from results and
   simulated evidence from native integration evidence.
5. Review requirement/task references when either changes. Any supplementary
   checkpoint is a snapshot until its owner refreshes and verifies it; stale
   snapshots must be identified, not presented as current passing evidence.
6. When complete, record the outcome and unresolved gaps, then archive the
   plan according to the project's normal documentation practice.

AI assistants should read the whole plan and linked constraints before acting,
follow dependencies, update the plan with observed evidence, and report
unexecuted checks. Other planning workflows may require additional artifacts
or their own task syntax; these IDs alone do not guarantee compatibility.

## Generate a traceability snapshot

The optional [snapshot generator](../../Build/plan_tools/generate_checkpoints.py)
uses Python 3.10 or later and the pinned Markdown and YAML libraries in
[requirements.txt](../../Build/plan_tools/requirements.txt). For example, from
the repository root on Windows:

```powershell
python -m venv .\TestResults\plan-tools-venv
.\TestResults\plan-tools-venv\Scripts\python.exe -m pip install -r .\Build\plan_tools\requirements.txt
.\TestResults\plan-tools-venv\Scripts\python.exe .\Build\plan_tools\generate_checkpoints.py `
    .\docs\implementation-plans\compression\plan.md `
    .\TestResults\compression-plan-snapshot
```

On Linux, use the virtual environment's `bin/python` in place of the Windows
`Scripts\python.exe`. Choose an output directory that does **not** already exist.
To run the generator's focused tests, use:

```powershell
.\TestResults\plan-tools-venv\Scripts\python.exe -m unittest discover -s .\Build\plan_tools -p test_generate_checkpoints.py
```

The generator checks the ID and plan-item conventions above and rejects
duplicate, missing, or undefined references. It creates a copy of the plan
with a requirement mapping table, a requirements-only `spec.md`, and YAML
checkpoints. Pass `--constitution <path>` to copy an existing constitution into
the snapshot; copying one does not ratify it. Existing output paths are
rejected, so choose a new directory for each run. Requirement and task
descriptions can use indented continuation lines; fenced code blocks are
ignored. A malformed requirement list item is an error. Withdrawn entries with
a reason remain in the copied plan but are excluded from active mappings;
active tasks cannot reference withdrawn requirements. The copied plan may need
additional adaptation for external gates that do not recognize withdrawals.

These are derived snapshots, not a full feature specification, a quality-gate
verdict, or proof of implementation. Both checkpoints deliberately record that
the quality gate has not run. The copied plan's relative links remain relative
to the source plan; consult the original for those links. An external gate may
also require an applicable constitution and additional specification or test
strategy details. Review the content and inputs before relying on its output.
Nothing automatically refreshes snapshots or runs this generator in CI.
