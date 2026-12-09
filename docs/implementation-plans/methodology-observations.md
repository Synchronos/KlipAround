# Planning methodology observations

This record captures observations from planning-methodology pilots for later
review. It is not a feature plan, a quality-gate verdict, or an instruction to
change the methodology.

## Compression pilot — 2026-12-04 UTC

- The implementation skill expects a separate full feature specification and
  constitution, whereas this pilot uses the authoritative single plan and
  contributor guidance. The generated requirements-only snapshot is not a
  full specification; no constitution or quality-gate verdict was fabricated.
- An independent legacy-provenance agent returned source/tag and installed
  module evidence but correctly left publication identity and transfer testing
  unproven. A Gallery download and separate tests were needed to establish
  those facts.
- A Pester `FullName` filter containing a parameterized case value selected
  zero tests despite exit code 0. Check selected test counts as well as exit
  codes.

The [compression plan](compression/plan.md) retains the implementation and
validation evidence. Earlier immutable snapshots may contain observations that
were subsequently moved here; they remain historical.
