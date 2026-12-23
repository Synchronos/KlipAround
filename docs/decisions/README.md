# Decisions

This directory contains KlipAround's architectural decision records (ADRs).

Records `0001` onward reconstruct earlier decisions from the implementation,
documentation, Git history, and available development-session history. Their
numbers follow the best-supported decision chronology, not the date the
records were written. `0000` remains the existing convention for using MADR;
it is not evidence that the convention predates the reconstructed decisions.
When several changes were made together, their relative ordering is
approximate. Original decision dates and alternatives are omitted when not
established by the available evidence.

Dates added to reconstructed records use Pacific calendar dates and reflect
decisions recorded in development-session history, not the dates the ADRs
were written or code was committed:

* **0006, 0007, 0008:** The framing/tracking, CRC32C hoisting, and bootstrap
  choices were requested on 2026-11-19 at 07:22, 07:30, and 07:58 UTC,
  respectively (2026-11-18 Pacific).
* **0014, 0015:** Phase 1 hardening and the UUIDv7 approach were approved on
  2026-11-23. See also the [historical Phase 1 record](../implementation-plans/archive/protocol-injection-remediation-plan.md#phase-1--immediate-hardening-no-protocol-version-bump).
* **0016, 0017:** The optional-auth phase and the decision to decline
  auth-by-default were requested on 2026-11-24 at 00:28 and 00:40 UTC,
  respectively (2026-11-23 Pacific). See the [historical Phase 3 decision](../implementation-plans/archive/protocol-injection-remediation-plan.md#phase-3--secure-by-default-protocol-evolution).

| ADR | Decision |
| --- | --- |
| [0000](0000-use-markdown-architectural-decision-records.md) | Use MADR 4.0 |
| [0001](0001-use-half-duplex-clipboard-transport.md) | Use a half-duplex clipboard protocol in a PowerShell module |
| [0002](0002-use-windows-clipboard-listener-with-polling-fallback.md) | Use a Windows clipboard listener with polling fallback |
| [0003](0003-use-xclip-for-linux-clipboard.md) | Use xclip for Linux X11 clipboard access; see the [current prerequisites](../../README.md#linux-clipboard-access) |
| [0004](0004-validate-and-stage-received-files.md) | Validate and stage received files |
| [0005](0005-retry-and-acknowledge-transfer-messages.md) | Retry and acknowledge transfer messages |
| [0006](0006-use-versioned-single-base64-framing.md) | Use versioned, single-Base64 framing and hash-based message tracking |
| [0007](0007-optimize-crc32c-in-powershell.md) | Optimize CRC32C in PowerShell |
| [0008](0008-generate-offline-bootstrap-installers.md) | Generate offline bootstrap installers |
| [0009](0009-build-isolated-gallery-packages.md) | Build isolated Gallery packages |
| [0010](0010-require-consent-for-clipboard-probes.md) | Require consent for clipboard probes |
| [0011](0011-validate-supported-platforms-in-ci.md) | Validate supported platforms in CI; see the [current Linux test instructions](../../CONTRIBUTING.md#simulated-versus-native-testing) |
| [0012](0012-publish-versioned-documentation-and-provenance.md) | Publish versioned documentation and provenance metadata; release-notes URL practice updated by [0020](0020-use-tagged-release-notes-page.md) |
| [0013](0013-include-tests-in-gallery-packages-for-validation.md) | Include tests in Gallery packages for release validation |
| [0014](0014-enforce-fail-closed-protocol-validation-guardrails.md) | Enforce fail-closed protocol validation guardrails |
| [0015](0015-use-monotonic-uuidv7-message-ids.md) | Use monotonic UUIDv7 message IDs |
| [0016](0016-add-optional-authkey-authentication-mode.md) | Add optional `-AuthKey` authenticated protocol mode |
| [0017](0017-decline-auth-required-by-default-evolution.md) | Decline auth-required-by-default protocol evolution |
| [0018](0018-negotiate-optional-per-block-gzip-compression.md) | Rejected: negotiate optional per-block GZip compression |
| [0019](0019-select-implementation-planning-style.md) | Proposed: select an implementation planning style |
| [0020](0020-use-tagged-release-notes-page.md) | Use the tagged GitHub release-notes page in package metadata |
| [0021](0021-evaluate-compression-algorithms.md) | Evaluate compression algorithms; approve Zstandard for further testing |
| [0022](0022-develop-zstandard-on-feature-branch.md) | Permit non-production Zstandard development before the production gate |
| [0023](0023-provisional-zstandard-wire-contract.md) | Define provisional Zstandard wire fields for branch development |
| [0024](0024-provisional-compression-architecture.md) | Proposed: document the branch compression architecture for production review |
| [0025](0025-support-windows-powershell-7-6.md) | Support PowerShell 7.6 on Windows |
| [0026](0026-approve-compression-for-beta.md) | Approve the compression design for beta, subject to release checks |

Use [adr-template.md](adr-template.md) for new records. See
[MADR](https://adr.github.io/madr/) and
[architectural decision records](https://adr.github.io/) for background.
