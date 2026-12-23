# AGENTS.md

KlipAround is a PowerShell module implementing a reliable, HDLC-inspired file transfer protocol over the clipboard. Source is in `Public/` (exported commands) and `Private/` (protocol, hashing, clipboard adapters); tests are in `Tests/`; packaging and tooling are in `Build/`; documentation is in `docs/`.

[CONTRIBUTING.md](CONTRIBUTING.md) is the authoritative contributor guide, and [.github/workflows/ci.yml](.github/workflows/ci.yml) defines authoritative tool versions and validation commands. Reference these sources rather than duplicating versions or command blocks.

## Development conventions

- Module code and its dependencies must use PowerShell and remain compatible with Windows PowerShell 5.1.
- Project meta-tools may use other suitable languages, including Python in `Build/plan_tools`. Packaging and test scripts in `Build/*.ps1` must remain PowerShell.
- Follow existing `Public/` and `Private/` organization and naming conventions. Keep platform-specific clipboard adapters separate from protocol logic.
- Never substitute process-local clipboard storage for unavailable native clipboard access.
- Preserve literal-path handling, filename validation, explicit overwrite behavior, and partial-file cleanup.
- Add focused regression tests for behavioral changes.
- Follow [.editorconfig](.editorconfig) for UTF-8 encoding, LF line endings, final newlines, and indentation (four spaces, two for YAML).
- Follow [PSScriptAnalyzerSettings.psd1](PSScriptAnalyzerSettings.psd1) and surrounding code conventions. Do not fix unrelated analyzer warnings.

## Validation and evidence

Follow [the existing checks](CONTRIBUTING.md#run-the-existing-checks) and the [CI workflow](.github/workflows/ci.yml).

- Import the module manifest and run tests in a fresh process for each PowerShell runtime.
- Run the smallest relevant checks before broader validation.
- Run PSScriptAnalyzer (errors only) and packaging checks in PowerShell 7.
- For documentation-only changes, validate links, anchors, and diagrams. Run module tests when executable examples or validation tooling change.
- Never link from tracked files to Git-ignored files. Use tracked summaries or
  stable published evidence instead; identify unavailable reports without
  implying they remain accessible. Check local link targets before committing.
- Report executed commands, results, skips, failures, and limitations accurately.
- Never treat skipped, filtered, or simulated tests as evidence of complete validation or native platform support.

## Execution blockers

Before requesting approval or changing a plan to unblock work, identify the known blockers and explain what they prevent, citing the applicable shareable requirements and locations. State whether the requested approval or change would resolve them, and offer practical alternatives with their limits. If a blocker or its rationale cannot be disclosed or is unknown, say so without inventing an explanation.

## Agent refusal diagnostics

VS Code runtime diagnostics are the preferred source of evidence for model requests, tool execution, and delegated agent activity. Enable diagnostic capture before starting agent work when investigating intermittent failures; capture may not be retroactive.

When an agent or delegated subagent encounters a refusal or unexplained execution failure:

1. Record the affected task, agent, timestamp, and last confirmed operation.
2. Preserve available error messages, response codes, and request identifiers.
3. Identify the originating request or tool invocation when observable.
4. Report whether execution stopped, continued, or was interrupted.
5. Distinguish confirmed observations from inferred causes; report unavailable provider rationale as unknown.

Use VS Code's Agent Debug Logs and Chat Debug view, when available, to correlate failures with model requests, tool invocations, and agent execution. Do not reconstruct missing prompts, invent refusal explanations, or claim access to provider-internal decisions. The complete host-assembled request or runtime diagnostics may be unavailable to the agent. Protect credentials, sensitive context, private paths, and confidential instructions in diagnostic reports. Routine successful operations require no additional agent-generated diagnostic records.

## Safety and authorization

### Clipboard operations

Native clipboard operations can overwrite clipboard contents without restoring them.

- Run the opt-in Linux native probe and transfer tests only with explicit operator approval in a disposable environment using a private X11 display, without host clipboard or RDP forwarding. The flag `KLIPAROUND_TEST_REAL_CLIPBOARD=1` is neither consent nor isolation.
- For a separate Windows-to-container RDP transfer test, the operator may explicitly approve using the Windows host clipboard. Use a disposable container and test data, prevent competing clipboard activity, and acknowledge that clipboard contents will be overwritten and not restored. Do not run the Linux opt-in tests in that RDP-connected display.
- Obtain explicit approval before running real transfers, benchmarks, or `Test-KlipAroundTransport -NoRestoreClipboard`.

See [simulated versus native testing](CONTRIBUTING.md#simulated-versus-native-testing).

### Sensitive information

- Never commit or share credentials, `-AuthKey` values, raw clipboard envelopes, private paths, generated installers, or temporary outputs.
- Treat `-Debug` output as sensitive because it may contain file contents.
- Do not expose sensitive information in logs, reports, or diagnostic output.

### Releases and security

- Publishing is maintainer-only and requires explicit authorization. Follow the [release checklist](docs/releasing.md).
- Never overwrite a published version or move an existing release tag.
- Report security vulnerabilities through the [security policy](SECURITY.md), not public issues or pull requests.

## Documentation requirements

Write README and help documentation, including comment-based and about help, in plain language where practical while preserving technical accuracy.

- **Public interface changes:** Update comment-based help, [about help](en-US/about_KlipAround.help.txt), the [README](README.md), and [release notes](RELEASE-NOTES.md).
- **Wire protocol changes:** Update the [protocol reference](docs/protocol-v2.md) and assess compatibility on both endpoints.
- **Architectural changes:** Add or supersede an [ADR](docs/decisions/README.md) and update the [architecture](docs/architecture.md).
- **Module version changes:** Review documents containing explicit version references.

When reconstructing architectural decisions, distinguish documented evidence from inference, leave uncertain dates unset, and identify unsupported rationale as unknown. Preserve historical decisions; document subsequent changes in new or superseding records.

## Implementation plans

For planned work, follow the active feature plan at `docs/implementation-plans/<feature>/plan.md` and the [implementation plan guide](docs/implementation-plans/README.md).

The planning format is a pilot (ADR 0019 is proposed). Its conventions are documented but not automatically enforced.

- Read the complete plan and linked constraints before implementation.
- Respect task dependencies, update the plan with observed evidence, and report unexecuted checks.

### Historical artifacts

Treat generated `snapshots/` and `docs/implementation-plans/archive/` as historical context, not current instructions.

Before relying on a snapshot:

1. Compare the SHA-256 recorded in its `review.md` against the current `plan.md`; a mismatch means the snapshot is stale.
2. Verify its review status.
3. Do not interpret generated mappings or checkpoints as passed quality gates. Generated checkpoints indicate that no gate was executed.

## Git policy

### Authorization

Determine the current branch using `git branch --show-current` before any commit decision. Recheck immediately before every commit; never rely on previously observed branch state.

**On `main`:**

- Every commit requires explicit user authorization specific to that commit.
- File modifications, successful tests, implementation completion, and prior commit approvals do not authorize another commit.
- Present the proposed commit summary and validation results before requesting authorization. Do not commit until approval is received.

**On other branches:**

- Autonomous commits are permitted within the user's requested task or approved implementation plan, subject to all other requirements.
- Individual commit approval is not required when those requirements are satisfied.
- Report created commits, including hashes and summaries.

**General restrictions:**

- Never create or switch branches without explicit authorization.
- Never push, force-push, amend, rebase, reset, or rewrite existing history without explicit authorization.
- Never commit unrelated changes or another contributor's changes without authorization.
- If HEAD is detached or the current branch cannot be determined, require explicit authorization before committing.
- Authorization for one operation does not authorize another.

### Commit cadence

On non-main branches, commit each cohesive, validated unit of task-owned work before starting the next independent unit. Include its related tests and documentation, and follow the staging, validation, and authorization requirements below. Do not accumulate completed units for a single end-of-task commit merely for convenience.

- At the start of work, inspect the branch and worktree and identify pre-existing changes; do not assume they belong to the current task.
- After completing a unit, validate it, stage only its changes, review the staged diff, commit, and verify the commit and remaining worktree.
- If a unit cannot be committed because validation, authorization, scope, or another requirement is unresolved, report the blocker and what remains uncommitted. Do not bypass the requirement or silently defer the commit.
- Before handing off, account for every completed task-owned change: commit it when permitted, or explicitly report why it remains uncommitted. Preserve unrelated work.

On `main`, or when detached or the branch is unknown, the authorization requirements above still apply; the cadence does not grant commit permission.

### Commit scope

Each commit must represent one cohesive, independently understandable, reversible change.

- Include related tests and documentation with the corresponding implementation.
- Exclude unrelated formatting, refactoring, and cleanup.
- Exclude temporary files, generated artifacts, logs, credentials, secrets, and environment-specific configuration unless explicitly required.
- Never assume all working-tree changes belong to the agent. Preserve unrelated staged and unstaged changes.

### Staging and validation

Before committing:

1. Inspect the current branch and working-tree status.
2. Review staged and unstaged changes and identify files or hunks belonging to the intended commit.
3. Stage only those changes, preferably using explicit paths or interactive staging.
4. Review the staged diff and run `git diff --check`.
5. Run applicable tests, linters, formatters, and build checks.
6. Verify acceptance criteria, inspect for sensitive information, and resolve merge conflicts.
7. Recheck the current branch and confirm authorization requirements are satisfied.

Additional restrictions:

- Avoid `git add .` and `git add -A` unless every affected change has been reviewed and belongs to the intended commit.
- Do not use `git commit -a` without reviewing every tracked modification.
- Never bypass Git hooks or required validation.
- Fix validation failures and rerun affected checks.
- If validation cannot be completed, disclose the limitation and obtain explicit authorization before committing, regardless of branch.

### Commit messages

Use [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/).

Format: `<type>[optional scope][!]: <imperative summary>`

An optional body and footer follow the subject, separated by blank lines.

Allowed types:

- `feat`: New functionality
- `fix`: Bug fixes
- `docs`: Documentation
- `refactor`: Nonfunctional code restructuring
- `perf`: Performance improvements
- `test`: Test additions or corrections
- `build`: Build system or dependencies
- `ci`: Continuous integration
- `chore`: Maintenance
- `style`: Formatting-only changes

Rules:

- Use lowercase types and concise, imperative subjects.
- Prefer subjects of 50 characters or fewer, without a trailing period.
- Separate the subject and body with a blank line.
- Explain nonobvious rationale in the body, wrapping lines at approximately 72 characters.
- Reference relevant issue identifiers when available.
- Mark breaking changes with `!` or a `BREAKING CHANGE:` footer.
- Never invent issue references, claim unperformed work, or add AI attribution unless repository policy requires it.

### Post-commit verification

After each commit:

1. Verify successful creation and confirm that only intended changes were included.
2. Inspect the remaining working-tree status.
3. Report the commit hash, summary, validation results, and outstanding issues.

On non-main branches, continue authorized work without requesting individual commit approval unless another restriction requires it. Never push automatically after committing.

## Pull requests

Follow [Before submitting](CONTRIBUTING.md#before-submitting) and use the [pull request template](.github/PULL_REQUEST_TEMPLATE.md).

Pull requests must describe the problem, focused changes, validation commands and observed results, and remaining gaps or unexecuted checks. Review `git diff --check` and the staged diff before submitting.
