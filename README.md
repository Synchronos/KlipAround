# KlipAround

KlipAround transfers files through a shared clipboard using PowerShell. For
example, you can transfer files between computers connected through Remote
Desktop clipboard redirection.

Run the sender on the computer with the files and the receiver on the computer
where you want to save them. They take turns sending data and status messages
through the clipboard. KlipAround checks the data and retries when needed.

KlipAround supports empty files and files whose last block contains a single
byte. Its protocol is inspired by HDLC; it is not intended for serial or modem
connections.

See the [release notes](RELEASE-NOTES.md) for changes by version.

## Documentation

| Document | Purpose |
| --- | --- |
| [Troubleshooting](docs/troubleshooting.md) | Find help with clipboard, terminal, transfer, and installation problems. |
| [Compatibility and validation](docs/compatibility.md) | See supported environments, test results, and what has not been verified. |
| [Protocol v2 reference](docs/protocol-v2.md) | Read the message format, transfer steps, retries, and limitations. |
| [arc42 architecture and C4 views](docs/architecture.md) | Explore the system design, deployment, and risks. |
| [Architectural decisions](docs/decisions/README.md) | Read the decisions behind the design. |
| [Contributing](CONTRIBUTING.md) | Set up a development environment and run checks. |
| [Release checklist](docs/releasing.md) | Validate, publish, and verify a release package. |
| [Security policy](SECURITY.md) | Understand the security model and report a vulnerability. |

These guides are in the [source repository](https://github.com/Synchronos/KlipAround).
The PowerShell Gallery package includes this README, the release notes, and
command and about help. It does not include the `docs` directory or the
contributor guide.

## Requirements

* Supported runtimes are Windows PowerShell 5.1 and PowerShell 7.1 through 7.7
  on Windows, and PowerShell 7.1 through 7.7 on Linux. PowerShell 7.0 on
  .NET Core 3.1 supports raw-only transfers.
  Zstandard compression is unavailable there, so KlipAround
  negotiates raw blocks and warns unless `-NoCompression` was requested.
  Other PowerShell 7 versions are best effort and are not part of the
  compatibility guarantee.
* Run KlipAround on both computers or sessions. They must share a text
  clipboard, for example through Remote Desktop clipboard redirection.
* On Linux, install `xclip` and use an accessible X11 or XWayland display.
  Native Wayland-only sessions and headless sessions without an X11 clipboard
  are not supported.

**Transfers, clipboard probes, and benchmarks replace clipboard contents.**
The probe cannot restore the previous contents.

See [compatibility and validation](docs/compatibility.md) for what has and has
not been verified.

### Linux clipboard access

On Linux, KlipAround uses `xclip` to read and write the clipboard and checks
for changes at intervals. Clipboard reads and writes have a timeout. A read
that starts near a message deadline may finish up to one polling interval
later. KlipAround stops a stalled `xclip` process and reports an error.

Linux clipboard integration tests replace clipboard contents and cannot
restore them. Before running them, get explicit operator approval. Use a
disposable environment with a private test X11 display, such as Xvfb. Do not
forward the host display or clipboard into it. The
`KLIPAROUND_TEST_REAL_CLIPBOARD` flag enables the tests but does not provide
approval or isolation. Do not enable it on a normal workstation or shared CI
runner. See the
[contributor instructions](CONTRIBUTING.md#simulated-versus-native-testing)
for the run and cleanup procedure.

## Design goals

KlipAround is designed to:

1. **Handle delayed clipboard updates.** The sender and receiver use
   acknowledgments, sequence numbers, and limited retries.
2. **Take turns.** Only one side sends at a time; the other side responds.
   This is called a half-duplex connection.
3. **Check file integrity.** The receiver checks each block and verifies the
   whole file with SHA-256 before accepting it.
4. **Transfer large files.** You can set the block size and the number of
   blocks sent before the sender waits for a response.
5. **Help diagnose problems.** The commands provide progress bars,
   `-Verbose` and `-Debug` output, and a clipboard probe.
6. **Work with PowerShell scripts.** Use separate send and receive commands
   and standard `Get-Help` topics.

## Exported cmdlets

The module exports these commands:

* `Send-KlipAround`
* `Receive-KlipAround`
* `New-KlipAroundBootstrap`
* `Test-KlipAroundTransport`
* `Test-KlipAroundPerformance`

It also provides these compatibility aliases:

* `Send-KlipAroundClip` -> `Send-KlipAround`
* `Receive-KlipAroundClip` -> `Receive-KlipAround`

## Protocol summary

KlipAround uses these message types, in order:

1. `HELLO` / `HELLO_ACK`
2. `FILE_META` / `FILE_META_ACK`
3. `DATA_BURST` / `ACK_REPORT` (windowed block transfer)
4. `FILE_EOF` / `FILE_EOF_ACK`
5. `FIN` / `FIN_ACK`

Each clipboard message is a text envelope containing:

* `-----BEGIN KLIPAROUND/2-----`
* JSON content containing Base64-encoded data blocks
* `-----END KLIPAROUND/2-----`

To check integrity, KlipAround uses:

* SHA-256 per data block by default (or CRC32C when selected)
* SHA-256 per file

If data or acknowledgments are missing:

* `ACK_REPORT` includes cumulative `AckNextSeq` and optional `MissingSeqs`.
* The sender resends the blocks in `MissingSeqs` before sending new blocks.
* If an acknowledgment is lost, the sender retries the burst up to `MaxRetries`
  times.
* After `FIN`, the receiver briefly waits to acknowledge retried completion messages.
* If a command exits before the transfer finishes, you must restart the transfer.

### Compression branch

On the compression development branch, the sender offers Zstandard by default.
If the receiver does not select it, the session uses raw blocks. If it does,
the sender compresses each block and sends it compressed only when the complete
serialized block is smaller. Otherwise it sends that block raw. A file can
contain both kinds of block. Compression errors do not silently trigger raw
fallback.

Use `-NoCompression` on either `Send-KlipAround` or `Receive-KlipAround` to
request a raw-only session. The receiver checks block checksums and the file
SHA-256 against the original bytes. It rejects invalid compressed blocks,
requests missing blocks again, and verifies the file before replacing an
existing destination.

The receiver limits compressed input and declared output to the negotiated
block size, at most 1 MiB, and limits the Zstandard frame window to 1 MiB.
The branch uses ZstdSharp.Port 0.9.1 through its managed byte-array API; this
API does not expose an enforced total decoder-allocation budget. The limits do
not cap all decoder-internal or PowerShell process memory. Clipboard ingestion
and transfer buffers are separate from these per-block limits. The design is
approved for beta, not stable production. Release validation remains open;
offline distribution evidence is accepted for the pre-deployment evaluation,
and Gallery installation remains a required post-deployment check.
The codec loads in PowerShell's shared process. KlipAround rejects the
conflicting assembly paths covered by its checks, but does not isolate the
codec from other modules or guarantee safety for every load order. If a
conflict prevents compression from loading, start a fresh PowerShell process
and retry, or use `-NoCompression` to request a raw-only session.

Simulated transfers with version 1.0.4 tested raw fallback in both directions,
with and without authentication. These tests do not establish native clipboard
or Remote Desktop compatibility or performance. Separate, limited evidence
for one isolated Linux clipboard configuration and one RDP configuration is
recorded in [compatibility and validation](docs/compatibility.md); neither is
a general compatibility guarantee.

## Installation

To load the module from its folder:

```powershell
Import-Module .\KlipAround.psd1 -Force
```

### Release package

To build a local NuGet package from a source checkout, use PowerShell with
Microsoft.PowerShell.PSResourceGet 1.1.0 or later:

```powershell
.\Build\New-KlipAroundPackage.ps1
```

The package is saved in `artifacts`. It includes the module, help, README,
license, bundled Zstandard runtime files and notices, and tests, but not
smoke-test artifacts. The offline bootstrap also includes the runtime files
and notices; it does not download them during installation. When copying the
module folder, keep its `lib` folder intact. Missing or conflicting runtime
files can prevent compressed transfers. If a loaded-assembly conflict is
reported, use a fresh PowerShell process or request a raw-only session with
`-NoCompression`. The build does not publish the package or overwrite an
existing one. Use `-OutputDirectory` to choose another location.
For a release, follow the additional provenance and validation requirements in
the [release checklist](docs/releasing.md); a local build alone does not meet
those requirements.

### Offline bootstrap

On a machine with KlipAround installed, create a self-contained installer:

```powershell
New-KlipAroundBootstrap -Path .\Install-KlipAround.ps1
```

Transfer the generated script to the offline computer. For example, on Windows,
copy its text to a shared clipboard:

```powershell
Get-Content -Raw .\Install-KlipAround.ps1 | Set-Clipboard
```

On the destination computer, paste the text into a `.ps1` file and run:

```powershell
.\Install-KlipAround.ps1 -Scope CurrentUser
```

Use `-Scope AllUsers` to install for all users. This normally requires
administrator privileges on Windows or write permission on Linux.

The installer puts KlipAround in a versioned directory under the default
module directory for the PowerShell edition running it. Run the installer in
each PowerShell edition that needs its own module directory. If you have
customized `PSModulePath`, you may need to add the directory or import the
installed manifest by its full path.

The installer leaves an existing installation of the same version unchanged
unless you use `-Force`. It preserves other version directories. Move or remove
an unversioned installation first. To replace an existing bootstrap script,
use `-Force` when you generate it.

The script contains a compressed ZIP archive encoded as MIME-style Base64.
Before installing, it checks the archive's SHA-256 hash for accidental
corruption. The hash does not verify who created the script. Run bootstrap
scripts only from sources you trust. The offline computer needs a supported
PowerShell installation. On Linux, transfers also need the clipboard
requirements listed above.

## Recommended workflow

The examples use Windows paths. On Linux, use existing Linux paths instead,
such as `/tmp/inbox`.

1. Start the receiver on the destination computer or session.
2. Start the sender on the source computer or session.
3. Keep both commands running until the transfer finishes.

### 1) Validate transport link

```powershell
Test-KlipAroundTransport -ProbeClipboardBytes 20000000 -NoRestoreClipboard
```

This probe tests the clipboard in the current environment. It replaces the
clipboard contents and cannot restore them. Without `-NoRestoreClipboard`, it
does not access the clipboard and reports that permission is required. A local
probe alone does not verify a transfer across Remote Desktop.

### 2) Receiver side

The destination folder must already exist:

```powershell
Receive-KlipAround -DestinationPath C:\Temp\Inbox -TimeoutSeconds 120 -Verbose
```

### 3) Sender side

```powershell
Send-KlipAround -Path C:\Temp\A.bin,C:\Temp\B.iso -WindowSize 16 -BlockSize 131072 -BlockChecksumAlgorithm SHA256 -TimeoutSeconds 120 -Verbose
```

## Important parameters

### Send-KlipAround

* `-Path`: files to send, including pipeline input. If an existing filename
  contains wildcard characters, it takes precedence over wildcard expansion.
* `-WindowSize` (default `16`): blocks sent before waiting for an acknowledgment
* `-BlockSize` (default `131072`): bytes per block
* `-BlockChecksumAlgorithm` (default `SHA256`): per-block checksum (`CRC32C` or
  `SHA256`)
* `-PrecomputeHash`: calculate file SHA-256 before transfer, which requires an
  extra file read; by default, KlipAround calculates it during transfer
* `-TimeoutSeconds` (default `90`): how long to wait for a response
* `-MaxRetries` (default `5`): retries before the transfer fails
* `-SessionId`: optional session identifier
* `-AuthKey`: optional shared key for authenticated messages; both sides must
  use the same key
* `-NoCompression`: do not offer compression; send raw blocks
* `-PassThru`: return a transfer summary

### Receive-KlipAround

* `-DestinationPath`: existing folder for received files
* `-TimeoutSeconds` (default `90`): how long to wait for a sender message
* `-Force`: replace existing files after verifying the received content
* `-SessionId`: optional session identifier
* `-AuthKey`: optional shared key; when set, the receiver requires authenticated
  messages and rejects unauthenticated senders
* `-NoCompression`: do not select compression, even if the sender offers it
* `-PassThru`: return the received files

Authentication is optional and does not encrypt file contents. With matching
keys, messages use HMAC-SHA256 signatures and session nonces. Use a trusted
clipboard connection. See the [security policy](SECURITY.md) for details.

## Diagnostics

* Use `-Verbose` to see transfer status.
* Use `-Debug` to see raw clipboard messages. These can contain file contents;
  handle the output carefully.
* The sender and receiver show progress for the whole transfer and each file.
* KlipAround warns you if it cannot clean up a clipboard listener or benchmark job.

## Get-Help topics

```powershell
Get-Help about_KlipAround
Get-Help Send-KlipAround -Full
Get-Help Receive-KlipAround -Full
Get-Help New-KlipAroundBootstrap -Full
Get-Help Test-KlipAroundTransport -Full
Get-Help Test-KlipAroundPerformance -Full
```

## Benchmarking block and window sizes

Use `Test-KlipAroundPerformance` to compare block and window sizes on the
current clipboard connection. It returns a recommendation based on the results.
The benchmark replaces clipboard contents. Use `-NoCompression` to force raw
blocks at both endpoints. The overall result, per-run results, summaries,
recommendation, and CSV rows report the requested mode as `RawOnly` or
`Opportunistic`; the latter does not mean compression was actually used.
Each benchmark generates new random input, so separate runs do not compare
identical bytes.

```powershell
Test-KlipAroundPerformance -BlockSizesKB 64,128,256,512 -WindowSizes 1,2,4,8 -BlockChecksumAlgorithms CRC32C,SHA256 -Iterations 5 -OutputCsvPath C:\Temp\kliparound-benchmark.csv
```

Each benchmark uses a new, uniquely named directory under the destination. It
does not overwrite existing files there. If the CSV output path already exists,
the benchmark overwrites that file.

## License

KlipAround is licensed under the [MIT License](./LICENSE).
