# AGENTS.md

KlipAround is a PowerShell module that implements a reliable, HDLC-inspired
file transfer protocol over the clipboard. Source is in `Public/` (exported
commands) and `Private/` (protocol, hashing, clipboard adapters); tests are in
`Tests/`; packaging and tooling are in `Build/`; documentation is in `docs/`.
[CONTRIBUTING.md](CONTRIBUTING.md) is the authoritative contributor guide, and
[.github/workflows/ci.yml](.github/workflows/ci.yml) is the authoritative
source for tool versions and validation commands. Do not copy versions or
command blocks into this file.

## Setup and validation

* Use the commands in CONTRIBUTING.md: import the manifest, then run the
  [module tests](CONTRIBUTING.md#run-the-existing-checks) in a fresh process
  per PowerShell runtime. Run the smallest relevant check first, then the
  broader suite.
* The PSScriptAnalyzer (errors only) and packaging checks run in PowerShell 7.
* Do not count skipped or filtered runs as full passing evidence. Report actual
  results, skips, and limitations; do not upgrade a support claim based on
  simulated tests alone.
* Before each evaluation step, record its purpose and exact command or
  delegated request, subject to the safety rules below. Afterward, record its
  outcome. If a provider refusal occurs, record its timestamp and request IDs,
  when available, the last confirmed operation, and any uncertainty about
  attribution. If execution is interrupted before the outcome is known, mark
  it unknown; do not infer the refused content or cause. The complete request
  assembled by the host may not be available in the session log.
* Documentation-only changes need link, anchor, and diagram checks, not a full
  module test run, unless they change executable examples or validation tooling.

## Conventions

* Module code and the scripts it depends on must be PowerShell and remain
  compatible with Windows PowerShell 5.1. Project meta-tools (for example the
  Python tooling in `Build/plan_tools`) may use another suitable language. The
  `Build/*.ps1` packaging and test scripts remain PowerShell.
* Follow the existing `Public`/`Private` organization and naming. Keep platform
  adapters separate from protocol logic, and do not replace unavailable native
  clipboard access with a process-local fallback.
* Preserve literal-path handling, filename validation, the explicit overwrite
  policy, and partial-file cleanup.
* Add focused regression cases to the existing test suite for changed behavior.
* [.editorconfig](.editorconfig) sets the file basics (UTF-8, LF, final newline,
  four-space indentation, two for YAML), and
  [PSScriptAnalyzerSettings.psd1](PSScriptAnalyzerSettings.psd1) holds the
  analyzer settings (errors only, as in CI). Match surrounding code, and do not
  fix unrelated analyzer warnings.

## Safety

* Native clipboard tests (the Linux probe and transfer cases enabled by
  `KLIPAROUND_TEST_REAL_CLIPBOARD=1`) overwrite the clipboard without
  restoring it. Run them only with explicit operator approval in a disposable
  environment using a private X11 display. The flag is not consent or
  isolation. See
  [simulated versus native testing](CONTRIBUTING.md#simulated-versus-native-testing).
* `Test-KlipAroundTransport -NoRestoreClipboard`, real transfers, and
  benchmarks also replace clipboard contents; do not run them without approval.
* Never commit or share credentials, `-AuthKey` values, raw clipboard
  envelopes, private paths, generated installers, or temporary outputs. `-Debug`
  output can include file contents.
* Publishing is a maintainer-only action that needs explicit authorization;
  follow the [release checklist](docs/releasing.md). Never overwrite a published
  version or move a release tag.

## Documentation obligations

* Write the README and help documentation, including comment-based and about
  help, in plain language as much as reasonably possible while preserving
  accuracy and necessary technical details.
* Public interface changes: update comment-based help,
  [about help](en-US/about_KlipAround.help.txt), the [README](README.md), and
  [release notes](RELEASE-NOTES.md).
* Wire changes: update the [protocol reference](docs/protocol-v2.md) and assess
  compatibility on both endpoints.
* Architectural changes: add or supersede an [ADR](docs/decisions/README.md) and
  update the [architecture](docs/architecture.md).
* When reconstructing a decision, distinguish source evidence from inference,
  leave uncertain dates unset, and identify unsupported rationale as unknown.
  Document later changes in a new or superseding record rather than silently
  changing the historical decision.
* Documents that state the current version (for example "KlipAround 1.0.4")
  must be reviewed whenever the module version changes.

## Planning artifacts

For planned work, follow the active feature's plan,
`docs/implementation-plans/<feature>/plan.md`, and the
[implementation plan guide](docs/implementation-plans/README.md). The plan
format is a pilot (ADR 0019 is proposed); the guide describes the conventions
but they are not automatically enforced. Read the whole plan and linked
constraints before acting, follow dependencies, update the plan with observed
evidence, and report unexecuted checks.

Generated snapshots under `snapshots/` and everything under
`docs/implementation-plans/archive/` are historical context, not current
instructions. Before using a snapshot as evidence, compare the SHA-256 in its
`review.md` with the current `plan.md` (a mismatch means stale) and check its
review status. Do not infer a passed quality gate from generated mappings:
generated checkpoints record that no gate was run.

## Pull requests

Follow [Before submitting](CONTRIBUTING.md#before-submitting): describe the
problem, focused changes, validation commands and results, and remaining gaps.
Review `git diff --check` and the staged diff. Use the
[pull request template](.github/PULL_REQUEST_TEMPLATE.md). Report security
issues per the [security policy](SECURITY.md), not in public issues or PRs.
