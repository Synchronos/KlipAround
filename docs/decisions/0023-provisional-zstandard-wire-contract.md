---
status: accepted
date: 2026-12-15
---

# Define a provisional Zstandard wire contract for branch development

## Context and Problem Statement

[ADR 0022](0022-develop-zstandard-on-feature-branch.md) permits non-production
Zstandard development but intentionally leaves the wire format undecided.
Implementing session negotiation requires a concrete offer, selection, and
block-encoding shape. The operator authorized a provisional, non-production
handshake on the compression branch while retaining the T017 and T019
production gates.

## Decision Drivers

* Keep old peers on the existing raw block format.
* Bind the codec selection to the authenticated message payload.
* Make the branch contract testable without treating it as production approval.

## Decision Outcome

Use the following provisional protocol-v2 payload fields on the compression
branch:

| Message or block | Field | Provisional meaning |
| --- | --- | --- |
| `HELLO` | `CompressionOffers: ["zstd"]` | Sender offers Zstandard. Omission means no compression is offered. |
| `HELLO_ACK` | `Compression: "zstd"` | Receiver selects the offered format. Omission means raw blocks for the session. |
| Data block | `Encoding: "zstd"` | This block's `Data` is one Zstandard frame; omission means raw bytes. |

The sender must reject a malformed selection or a selection it did not offer.
The receiver selects Zstandard only when it was offered and the receiver has
not been run with `-NoCompression`. The sender omits its offer with
`-NoCompression`. The session selection is immutable and is repeated on every
`HELLO_ACK`, including retries. Authentication signatures continue to cover
the payload fields.

This contract is provisional and branch-only. It does not approve the
dependency for release, establish production compliance with revised REQ-005,
or establish compatibility with released peers. It does not claim a hard
bound on total decoder or process memory. T017/T019 remain production gates
before merge to `main` or deployment. Revise this ADR if pre-deployment review
changes the contract.

### Consequences

* Both endpoints can implement and test the same explicit branch contract.
* Legacy peers that do not negotiate continue using raw blocks.
* The protocol reference and tests must label this contract provisional until
  T019 is completed.
* No wire-compatibility or production-readiness claim follows from this ADR.

## More Information

See the [compression plan](../implementation-plans/compression/plan.md),
[protocol-v2 reference](../protocol-v2.md), and [ADR 0021](0021-evaluate-compression-algorithms.md).
