---
status: rejected
date: 2026-12-09
---

# Negotiate optional per-block GZip compression

## Context and Problem Statement

Clipboard capacity and update latency vary across endpoints. Base64 expands
binary blocks, while many source files are already compressed or otherwise
incompressible. Compression should reduce clipboard payloads when it helps
without requiring peers to support compression or making incompressible blocks
larger.

## Decision Drivers

* Preserve raw-block interoperability with existing protocol-v2 peers.
* Reduce serialized clipboard payload size for compressible data.
* Keep memory bounded by the existing block/window model.
* Preserve block checksums and whole-file SHA-256 semantics.
* Avoid an additional runtime package across Windows PowerShell 5.1 and
  PowerShell 7.
* Make raw-only transfers easy to select for testing, benchmarking, and
  troubleshooting.

## Considered Options

* Keep raw blocks only.
* Negotiate optional GZip/DEFLATE and use it per block only when the serialized
  representation becomes smaller.
* Use Brotli as the only compressed format.
* Add an external compression dependency with a high-speed codec such as
  Zstandard or LZ4.

## Decision Outcome

**Rejected on 2026-12-09.** The proposed built-in `GZipStream` approach did
not meet the strict single-member validation gate in the
[compression plan](../implementation-plans/compression/plan.md#validation-and-evidence).
On both tested Windows runtime families it returned decoded data for a
truncated trailer and accepted trailing bytes; concatenated-member behavior
also differed between runtimes. Additional raw DEFLATE and ZIP probes could
return the expected bytes without detecting an incomplete stream. These
results do not prove that every possible GZip validator fails; they do not
establish a suitable dependency-free validator for this proposal.

[ADR 0021](0021-evaluate-compression-algorithms.md) records the subsequent
decision to evaluate Zstandard further. It does not approve a production
codec or wire format. The original proposal follows for historical context;
its Brotli availability statement refers to the built-in .NET API, not
third-party libraries tested later.

Proposed option: "Negotiate optional GZip/DEFLATE and use it per block only
when the serialized representation becomes smaller", to reduce payload size
when useful while retaining raw-block interoperability.

The sender advertises `CompressionOffers: ["gzip"]` in the `HELLO` payload.
The receiver selects an offered algorithm using
`HELLO_ACK.CompressionAlgorithm`. An absent selection means raw blocks for the
whole session, including when a peer does not recognize the optional offer.
A sender must reject a selection it did not offer and must not send compressed
blocks before affirmative selection.

After negotiation, each block is compressed independently. The sender uses
GZip only if the complete serialized block, including Base64 and compression
metadata, is smaller than its raw representation; otherwise it sends the
existing raw block. Compressed blocks declare the compressed byte length and
retain the original uncompressed length and checksum. The receiver bounds
decompression by the negotiated block size, checks the restored length, and
validates the existing checksum against the original bytes. File metadata,
block counts, and whole-file SHA-256 continue to describe the original file.

Use the built-in .NET `GZipStream` implementation for the initial format. It
is available on the .NET Framework runtime used by Windows PowerShell 5.1 and
on modern .NET used by PowerShell 7. Brotli is not available on .NET
Framework, so it cannot be the only algorithm across the supported runtime
matrix. See the [.NET GZipStream API](https://learn.microsoft.com/en-us/dotnet/api/system.io.compression.gzipstream?view=netframework-4.8.1)
and [.NET BrotliStream API](https://learn.microsoft.com/en-us/dotnet/api/system.io.compression.brotlistream?view=net-8.0).
Compression-level selection remains an implementation detail to be benchmarked;
it is not negotiated on the wire.

Provide a proposed `-NoCompression` switch on `Send-KlipAround` and
`Receive-KlipAround`. The sender omits `CompressionOffers`; the receiver
declines offered algorithms. Setting the switch at either endpoint therefore
forces raw blocks for the session. Provide the same switch on
`Test-KlipAroundPerformance` and apply it to both internal endpoints, so the
same benchmark matrix can be run in raw-only and opportunistic modes. The
switch is not transmitted as a protocol field.

This is a proposal only. The protocol reference records its proposed fields,
block representation, compatibility behavior, and validation constraints.
Implementation requires interoperability tests against an unchanged 1.0.4
peer before treating optional-field compatibility as established.

### Consequences

* Good, because compressible blocks can use less clipboard text and may reduce
  transfer time on capacity- or latency-constrained links.
* Good, because per-block size comparison leaves already-compressed or
  incompressible blocks in the current raw format.
* Good, because peers that do not negotiate a compressor continue using the
  existing raw-block representation.
* Good, because either endpoint can force raw-only behavior for focused tests,
  performance comparisons, or diagnosis without changing the wire protocol.
* Bad, because compression and bounded decompression add CPU cost and protocol
  validation paths.
* Bad, because older peers must never receive compressed blocks; compatibility
  depends on correct negotiation and repeatable handshake behavior.
* Bad, because GZip is not necessarily the best ratio or speed for every file
  and runtime; representative benchmarks are required.

### Confirmation

Before accepting this decision for implementation:

* Test offer/selection, no selection, unsupported peers, and invalid
  selections, including authenticated negotiation.
* Test `-NoCompression` at each transfer endpoint and verify that the
  performance benchmark applies it to both internal endpoints and identifies
  the selected mode in its results.
* Verify bidirectional interoperability with the released 1.0.4 package.
* Test mixed raw/compressed bursts, incompressible input, malformed/truncated
  compressed data, declared-length mismatch, and maximum-size decompression
  bounds.
* Run compression/decompression benchmarks on Windows PowerShell 5.1, PowerShell
  7 on Windows, and PowerShell 7 on Linux with representative compressible,
  random, and already-compressed files. Compare actual serialized envelope size
  and end-to-end transfer time, not compression ratio alone.
