# Derived requirements snapshot

Extracted from the source plan for review; this is not a complete feature specification.

## Requirements

- **REQ-001**: Capable peers negotiate a session compression format; an absent selection produces raw blocks, an unoffered selection is rejected, and negotiation remains stable through retries.
- **REQ-002**: The sender chooses compression independently per block only when its complete serialized representation is smaller; otherwise it uses the existing raw format.
- **REQ-003**: The receiver accepts mixed negotiated compressed and raw blocks, restores original bytes in sequence, and preserves retries and file boundaries.
- **REQ-004**: Lengths and block/file checksums describe original bytes; an unverified file is never promoted over an existing destination.
- **REQ-005**: The receiver bounds compressed input and decompressed output and rejects malformed, truncated, trailing, oversized, unnegotiated, or length/checksum-mismatched compressed data.
- **REQ-006**: `-NoCompression` suppresses the sender's offer or the receiver's selection; either endpoint forces a raw session.
- **REQ-007**: `Test-KlipAroundPerformance -NoCompression` applies the setting to both internal endpoints and identifies the mode in results.
- **REQ-008**: Existing v2 peers interoperate through raw fallback in both sender/receiver directions, including authentication where supported.
- **REQ-009**: Compression failures surface explicitly and do not silently masquerade as successful raw fallback.
- **REQ-010**: The feature works on supported Windows PowerShell 5.1 and PowerShell 7 Windows/Linux runtimes without a new runtime dependency.
- **REQ-011**: Public help and relevant user, protocol, architecture, and release documentation describe implemented behavior and limitations.
- **REQ-012**: Benchmarks compare raw and opportunistic transfers using matched inputs and record serialized sizes, end-to-end times, environments, and limitations without asserting an unsupported speed guarantee.
