# Compatibility and validation record

This record distinguishes intended support, automated coverage, and actual
transport verification. It is not a certification of every terminal or remote
desktop product. The 1.0.1 release evidence below is historical; the current
runtime policy is Windows PowerShell 5.1 and PowerShell 7.1 through 7.7 on
Windows, and PowerShell 7.1 through 7.7 on Linux, plus raw-only transfers on
PowerShell 7.0/.NET Core 3.1.
Zstandard compression is unavailable on 7.0; the module warns and automatically
negotiates raw blocks. Other PowerShell 7 versions are best effort.

## Supported configurations

| Environment | Intended support and prerequisites | Evidence boundary |
| --- | --- | --- |
| Windows PowerShell 5.1 on Windows | Supported. Requires access to the desktop text clipboard. Listener with polling fallback. | Full suite and a same-session native clipboard probe passed on Windows PowerShell 5.1.26100.10248. |
| PowerShell 7.7 on Windows | Supported. Requires access to the desktop text clipboard. Listener with polling fallback. | PowerShell 7.7.1 passed the suite, guest-local native transfers, and host-to-Sandbox RDP transfers in the configurations below. |
| PowerShell 7.6 on Windows | Supported. Requires access to the desktop text clipboard. Listener with polling fallback. | PowerShell 7.6.11 passed the suite, guest-local native transfers, and host-to-Sandbox RDP transfers in the configurations below. |
| PowerShell 7.5 on Windows | Supported. Requires access to the desktop text clipboard. Listener with polling fallback. | PowerShell 7.5.13 passed the Sandbox suite (261 passed, 0 failed, 20 skipped), guest-local native transfers, and host-to-Sandbox RDP transfers described below. |
| PowerShell 7.1 on Windows | Supported; desktop clipboard. | See below. |
| PowerShell 7.1 on Linux | Supported. Requires `xclip` on PATH and an accessible X11 or XWayland display. | PowerShell 7.1.0 passed full simulated/private-Xvfb suites and all four Linux-to-Linux RDP transfers with Pester 5.7.1. This is not equivalent CI evidence. |
| PowerShell 7.2 on Windows | Supported. Requires access to the desktop text clipboard. Listener with polling fallback. | PowerShell 7.2.24 passed the Sandbox suite (261 passed, 0 failed, 20 skipped), guest-local transfers, and host-to-Sandbox RDP transfers. The suite used Pester 5.7.1, not CI's version. |
| PowerShell 7.2 on Linux | Supported. Requires `xclip` on PATH and an accessible X11 or XWayland display. | PowerShell 7.2.7 passed full simulated/private-Xvfb suites and all four Linux-to-Linux RDP transfers with Pester 5.7.1. This is not equivalent CI evidence. |
| PowerShell 7.3 on Windows | Supported. Requires access to the desktop text clipboard. Listener with polling fallback. | PowerShell 7.3.12 passed the Sandbox suite (261 passed, 0 failed, 20 skipped), guest-local transfers, and host-to-Sandbox RDP transfers. The suite used Pester 5.7.1, not CI's version. |
| PowerShell 7.3 on Linux | Supported. Requires `xclip` on PATH and an accessible X11 or XWayland display. | PowerShell 7.3.9 passed full simulated/private-Xvfb suites and all four Linux-to-Linux RDP transfers with Pester 5.7.1. This is not equivalent CI evidence. |
| PowerShell 7.4 on Windows | Supported. Requires access to the desktop text clipboard. Listener with polling fallback. | PowerShell 7.4.22 passed the Sandbox suite (261 passed, 0 failed, 20 skipped), guest-local native transfers, and host-to-Sandbox RDP transfers described below. |
| PowerShell 7.4 on Linux | Supported. Requires `xclip` on PATH and an accessible X11 or XWayland display. | PowerShell 7.4.6 passed full simulated/private-Xvfb suites and all four Linux-to-Linux RDP transfers with Pester 6.2.0. |
| PowerShell 7.5 on Linux | Supported. Requires `xclip` on PATH and an accessible X11 or XWayland display. | PowerShell 7.5.0 passed full simulated and private-Xvfb suites, including native file transfer, plus raw/compressed Linux-to-Linux RDP transfers. |
| PowerShell 7.6 on Linux | Supported. Requires `xclip` on PATH and an accessible X11 or XWayland display. | PowerShell 7.6.0 passed the recorded full simulated suite, strict legacy checks, and an isolated private-Xvfb native transfer case. |
| PowerShell 7.7 on Linux | Supported. Requires `xclip` on PATH and an accessible X11 or XWayland display. | PowerShell 7.7.0 passed full simulated and private-Xvfb suites, including native file transfer, plus raw/compressed Linux-to-Linux RDP transfers. |
| PowerShell 7.0/.NET Core 3.1 | Raw-only transfers supported; compression unavailable. The module warns and automatically negotiates raw blocks. | Simulated transfers and legacy-peer cases passed on Windows and Linux PowerShell 7.0.0. The Linux clipboard probe passed earlier; native file transfers remain unverified on both platforms. |
| Other PowerShell 7 configurations | Best effort; not part of the compatibility guarantee. | No promotion beyond the listed runtime/platform configurations. |
| Native Wayland-only | Unsupported without an X11-compatible clipboard path. | No native Wayland adapter. |
| Headless session without a desktop clipboard | Unsupported. | Terminal copy/paste UI is not a substitute for OS clipboard access by the process. |
| macOS | No support commitment. | Not in the documented runtime platform set or CI matrix. |

## Runtime test matrix

The compression-branch results below distinguish full suites from focused
selectors. Skips and tests not run are not passes. Linux native probes used
disposable, network-disabled containers with no host mounts or inherited
display/WSLg access and a private Xvfb display. The earlier Windows native
probes used the operator-approved host clipboard and did not restore its
previous contents. Sandbox-local transfers used a separate guest clipboard.

| Runtime or endpoint pair | Support | Simulated tests | Native clipboard / transport tests | Test environment and isolation | Strict 1.0.4 interoperability |
| --- | --- | --- | --- | --- | --- |
| Windows PowerShell 5.1.26100.10248 | Supported | Full suite before 7.0 test adaptations: 262 passed, 0 failed, 19 skipped; affected tests afterward: 49 passed, 0 failed, 232 not run (2026-12-19). | Same-session 4,096-byte probe passed and round-tripped; not a two-process transfer. | Windows host desktop; explicit approval; clipboard contents were not restored. | 25 passed, 0 failed, 1 disabled native case skipped; 239 not run (2026-12-16). |
| PowerShell 7.7.1 on Windows | Supported | Full suite before 7.0 test adaptations: 261 passed, 0 failed, 20 skipped; affected tests afterward: 49 passed, 0 failed, 232 not run (2026-12-19). | Same-session 4,096-byte probe passed and round-tripped; not a two-process transfer. | Windows host desktop; explicit approval; clipboard contents were not restored. | 25 passed, 0 failed, 1 disabled native case skipped; 239 not run (2026-12-16). |
| PowerShell 7.7.1 in Windows Sandbox | Supported | Full suite: 261 passed, 0 failed, 20 skipped; exit 0 (2026-12-19). | Two guest processes transferred a synthetic file in raw and compressed modes; hashes and encodings matched. | Networking and host clipboard redirection disabled; Pester 6.2.0; default vGPU. | The strict runner was not used. |
| PowerShell 7.6.11 in Windows Sandbox | Supported | Full suite: 261 passed, 0 failed, 20 skipped; exit 0 (2026-12-20). | Two guest processes transferred a synthetic file in raw and compressed modes; hashes and encodings matched. | Networking and host clipboard redirection disabled; Pester 6.2.0; default vGPU. | The strict runner was not used. |
| Windows host ↔ Sandbox, PowerShell 7.7.1 on both endpoints (RDP) | One verified configuration | Not a simulated test. | Bidirectional clipboard probes and four raw/compressed transfers passed; endpoint exit codes, hashes, and encodings matched (2026-12-19). | Networking disabled; host clipboard redirection enabled; approved host clipboard overwrite was not restored. | Not run as a strict 1.0.4 interoperability test. |
| Windows host ↔ Sandbox, PowerShell 7.6.11 on both endpoints (RDP) | One verified configuration | Not a simulated test. | Bidirectional clipboard probes and four raw/compressed transfers passed; endpoint exit codes, hashes, and encodings matched (2026-12-20). | Networking disabled; host clipboard redirection enabled; approved host clipboard overwrite was not restored. | Not run as a strict 1.0.4 interoperability test. |
| PowerShell 7.0.0 on Windows | Raw-only support; compression unavailable, with automatic raw negotiation and warning. | Full suite with Pester 5.7.1: 232 passed, 0 failed, 49 skipped; simulated multi-file selector: 25 passed, 0 failed, 1 native case skipped, 255 not run (2026-12-19 UTC). | Native file transfer not tested. | Portable PowerShell on Windows; simulated clipboard. | All four legacy pairings passed within the multi-file selector; the strict runner was not used. |
| PowerShell 7.0.0 on Linux | Raw-only support; compression unavailable, with automatic raw negotiation and warning. | Full suite with Pester 5.7.1: 239 passed, 0 failed, 42 skipped; simulated multi-file selector: 25 passed, 0 failed, 1 native case skipped, 254 not run (2026-12-19 UTC). Earlier pre-fallback focused selector: 53 passed, 29 failed, 4 skipped, 190 not run. | Earlier native probe/round-trip selector: 2 passed, 0 failed, 0 skipped. Native file transfer was not established. | Simulated tests in a network-disabled disposable container without configured mounts; earlier native probe used private Xvfb. | All four legacy pairings passed within the multi-file selector; the strict runner was not used. |
| PowerShell 7.1.0 on Linux | Supported; earlier focused evidence below | Focused selector: 82 passed, 0 failed, 4 skipped, 190 not run; exit 0. | Native probe/round-trip selector: 2 passed, 0 failed, 0 skipped. Native file transfer was not established. | Network-disabled disposable container, no mounts or inherited display/WSLg access, private Xvfb. | No strict result recorded. |
| PowerShell 7.2.7 on Linux | Supported; earlier focused evidence below | Focused selector: 82 passed, 0 failed, 4 skipped, 190 not run; exit 0. | Native probe/round-trip selector: 2 passed, 0 failed, 0 skipped. Native file transfer was not established. | Network-disabled disposable container, no mounts or inherited display/WSLg access, private Xvfb. | No strict result recorded. |
| PowerShell 7.3.9 on Linux | Supported; earlier focused evidence below | Focused selector: 82 passed, 0 failed, 4 skipped, 190 not run; exit 0. | Native probe/round-trip selector: 2 passed, 0 failed, 0 skipped. Native file transfer was not established. | Network-disabled disposable container, no mounts or inherited display/WSLg access, private Xvfb. | No strict result recorded. |
| PowerShell 7.4.6 on Linux | Supported; earlier focused evidence below | Focused selector: 82 passed, 0 failed, 4 skipped, 190 not run; exit 0. | Native probe/round-trip selector: 2 passed, 0 failed, 0 skipped. Native file transfer was not established. | Network-disabled disposable container, no mounts or inherited display/WSLg access, private Xvfb. | No strict result recorded. |
| PowerShell 7.5.0 on Linux | Supported | Full simulated suite: 268 passed, 0 failed, 13 skipped, 0 not run; exit 0 (2026-12-19 UTC). | Full private-Xvfb suite: 271 passed, 0 failed, 10 skipped, 0 not run; exit 0, including native probes and file transfer (2026-12-19 UTC). | Ubuntu 24.04.1, .NET 9.0.1, Pester 6.2.0; separate network-disabled disposable containers without host mounts or inherited display/WSLg access. | Verified 1.0.4 package included in both full suites; no strict-runner result. Earlier 28-test selection included legacy cases but was not a strict-runner result. |
| PowerShell 7.6.0 on Linux | Supported | Full simulated suite: 268 passed, 0 failed, 13 skipped; exit 0 (2026-12-19 UTC). Earlier focused selector: 82 passed, 0 failed, 4 skipped, 190 not run. | Private-Xvfb probe: 2 passed; multi-file selection: 26 passed, including one native file-transfer case; no failures or skips (2026-12-19 UTC). | Network-disabled disposable container without host mounts; private Xvfb for native tests. | Strict runner: 25 passed, 0 failed, 1 native case skipped, 255 not run; exit 0 (2026-12-19 UTC). |
| PowerShell 7.7.0 on Linux | Supported | Full simulated suite: 268 passed, 0 failed, 13 skipped, 0 not run; exit 0 (2026-12-19 UTC). | Full private-Xvfb suite: 271 passed, 0 failed, 10 skipped, 0 not run; exit 0, including native probes and file transfer (2026-12-19 UTC). | Ubuntu 24.04.1, .NET 11.0.0, Pester 6.2.0; separate network-disabled disposable containers without host mounts or inherited display/WSLg access. | Verified 1.0.4 package included in both full suites. Earlier strict runner: 25 passed, 0 failed, 1 disabled native case skipped; 239 not run (2026-12-16). No fresh strict-runner result. |
| Windows PowerShell 7.7.1 ↔ Linux PowerShell 7.5.0 (RDP) | One verified configuration | Not a simulated test. | Four 21,000-byte transfers passed, raw and compressed each direction; SHA-256 matched (4,096-byte blocks, window 1, no authentication; 2026-12-18 UTC). | Disposable Linux xrdp endpoint, no configured host mounts; one Windows-client-to-xrdp setup. Windows host clipboard overwrite was approved and not restored. | Not run as a strict 1.0.4 interoperability test. |
| Linux PowerShell 7.5.0 ↔ Linux PowerShell 7.5.0 (RDP) | One verified configuration | Not a simulated test. | Four 21,000-byte transfers passed, raw and compressed each direction; all eight endpoints exited 0 and SHA-256 matched (4,096-byte blocks, window 1, no KlipAround authentication; 2026-12-19 UTC). | Two disposable containers on an internal network; FreeRDP 2.11.5 on private Xvfb connected to xrdp 0.9.24/Xorg. Fresh pinned server certificate; no host clipboard or published ports. | Not run as a strict 1.0.4 interoperability test. |
| Linux PowerShell 7.6.0 ↔ Linux PowerShell 7.6.0 (RDP) | One verified configuration | Not a simulated test. | Four 21,000-byte transfers passed, raw and compressed each direction; SHA-256 matched (4,096-byte blocks, window 1, no KlipAround authentication; 2026-12-19 UTC). | Two disposable containers on a dedicated internal network; FreeRDP on private Xvfb connected to an xrdp Xorg session. No host clipboard was used. | Not run as a strict 1.0.4 interoperability test. |
| Linux PowerShell 7.7.0 ↔ Linux PowerShell 7.7.0 (RDP) | One verified configuration | Not a simulated test. | Four 21,000-byte transfers passed, raw and compressed each direction; all eight endpoints exited 0 and SHA-256 matched (4,096-byte blocks, window 1, no KlipAround authentication; 2026-12-19 UTC). | Two disposable containers on an internal network; FreeRDP 2.11.5 on private Xvfb connected to xrdp 0.9.24/Xorg. Fresh pinned server certificate; no host clipboard or published ports. | Not run as a strict 1.0.4 interoperability test. |

The recorded PowerShell 7.0–7.3 runs used Pester 5.7.1. Pester 6.2.0 did not
initialize in the tested Linux 7.0.0, 7.1.0, 7.2.7, and 7.3.9 configurations;
this does not establish its behavior on every patch release or platform. Using
Pester 5.7.1 is a tooling deviation from CI's version, not equivalent CI
evidence. The earlier focused selector
on 7.0.0 exposed a compression-assembly load failure; its earlier broader
transfer-group run also failed (8 passed, 20 failed) and is not passing
evidence. The post-fallback simulated results above do not establish why each
earlier failure occurred. Of the 7.0 full-suite skips, 31 on each platform
were compression-dependent tests; the rest included platform-specific and
native clipboard cases. Skipped tests do not establish compression or native
transfer support. A broader transfer-group batch was stopped after the 7.1
run remained active for more than five minutes; it produced no additional
completed results. The native probe selector above does not include file
transfers.

Follow-up diagnosis (2026-12-18): a Pester 5.7.1 run filtered to the
PowerShell 7.0 Zstandard block-codec tests selected 10 tests; 1 passed and 9
failed on a `FileLoadException` for
`System.Runtime.CompilerServices.Unsafe, Version=6.0.0.0`. A standalone
`netcoreapp3.1` application referencing the same ZstdSharp.Port 0.9.1 package
completed a codec round-trip on the exact .NET Core 3.1.2 runtime. This
narrows the observed failure to the module's PowerShell assembly-loading
path; it does not establish a general incompatibility between ZstdSharp and
.NET Core 3.1. A separate standalone PowerShell 7.0 script also passed when
it loaded the package DLLs in a test-only isolated `AssemblyLoadContext`;
direct loading in the default context still failed. The dependency package
emitted a warning that Unsafe 6.1.0 does not support or has not been tested
with `netcoreapp3.1`. This is a loader prototype, not a module fix. The later
operator decision keeps PowerShell 7.0 available for raw-only transfers; the
module's asset selector rejects .NET Core 3.1 for compression and its Core
3.1 codec assets are not shipped.

The Linux runtime image inputs, archive hashes, test commands, and additional
T015 evidence are recorded in the active
[compression implementation plan](implementation-plans/compression/plan.md).

The RDP evidence covers one Windows-client-to-xrdp configuration, seven
FreeRDP-to-xrdp container configurations, and seven Windows host-to-Sandbox
configurations, not benchmarks or general RDP certification. The detailed
evidence is recorded in the active compression plan.

Both endpoints must use protocol v2; v1 is incompatible. Transfers cannot
resume after a command exits. See [protocol semantics](protocol-v2.md) and
[operational troubleshooting](troubleshooting.md).

## Sequential Linux validation (2026-12-19 UTC)

The operator authorized full simulated/private-Xvfb suites and real
Linux-to-Linux RDP transfers for remaining best-effort runtimes, one version
at a time, including retries. A runtime is promoted only after all three
tiers pass. PowerShell 7.0 already has raw-only support and is not part of
this expansion. Windows classifications and production approvals are unchanged.

| Runtime | Full simulated suite | Full private-Xvfb suite | Linux-to-Linux RDP | Image and runtime |
| --- | --- | --- | --- | --- |
| 7.1.0 | 268 passed, 0 failed, 13 skipped, 0 not run; exit 0. | 271 passed, 0 failed, 10 skipped, 0 not run; exit 0, including native file transfer. | Four raw/compressed transfers passed in both directions; all eight endpoints exited 0, hashes matched, six blocks each. | Image `sha256:521418d34e12a33ccb232027e235d392fd2d63c7e72dfa5b92f50aa3962971e9`; Ubuntu 20.04.1, .NET 5.0.0, Pester 5.7.1. |
| 7.2.7 | 268 passed, 0 failed, 13 skipped, 0 not run; exit 0. | 271 passed, 0 failed, 10 skipped, 0 not run; exit 0, including native file transfer. | Four raw/compressed transfers passed in both directions; all eight endpoints exited 0, hashes matched, six blocks each. | Image `sha256:91410df0715afa87db178dcc5c1a4c1ee5fcc5d1009af19bc43fb79b75d87b7a`; Ubuntu 22.04.1, .NET 6.0.10, Pester 5.7.1. |
| 7.3.9 | 268 passed, 0 failed, 13 skipped, 0 not run; exit 0. | 271 passed, 0 failed, 10 skipped, 0 not run; exit 0, including native file transfer. | Four raw/compressed transfers passed in both directions; all eight endpoints exited 0, hashes matched, six blocks each. | Image `sha256:12ca13ebdb072857bcbbdd2ff49866f13b80a3dd8619bdff87e57131921407e1`; Ubuntu 22.04.3, .NET 7.0.13, Pester 5.7.1. |
| 7.4.6 | 268 passed, 0 failed, 13 skipped, 0 not run; exit 0. | 271 passed, 0 failed, 10 skipped, 0 not run; exit 0, including native file transfer. | Four raw/compressed transfers passed in both directions; all eight endpoints exited 0, hashes matched, six blocks each. | Image `sha256:3a8f829af415f3569a36650d7514415a1706d5656bea17491666d8a2285640d0`; Ubuntu 22.04.5, .NET 8.0.10, Pester 6.2.0. |

The earlier focused 7.1 through 7.4 rows in the runtime matrix are historical
results; this table records their subsequent full-suite and RDP validation.

The 7.1 image used the digest-pinned base in the
[runtime input table](implementation-plans/compression/plan.md#linux-powershell-runtime-matrix-2026-12-18).
Observed packages were xclip `0.13-1`, Xvfb `2:1.20.13-1ubuntu1~20.04.20`,
xrdp `0.9.12-1ubuntu0.1`, xorgxrdp `1:0.2.12-1`, and FreeRDP
`2.6.1+dfsg1-0ubuntu0.20.04.2`. The module inputs came from source commit
`243332c`; the corrected RDP runner was tested from the working checkout.

The 7.2 image used its digest-pinned base in the same input table and source
commit `e6f90ef`. Packages were xclip `0.13-2`, Xvfb
`2:21.1.4-2ubuntu1.7~22.04.16`, xrdp `0.9.17-2ubuntu3.1`, xorgxrdp
`1:0.2.17-1build1`, and FreeRDP `2.6.1+dfsg1-3ubuntu2.11`. All three tiers
passed without retries; all disposable containers and the RDP network were
removed. PowerShell 7.2 is now supported on Linux, with Windows best effort.

The 7.3 image used its digest-pinned base in the same input table and source
commit `93524f3`. Its clipboard/RDP package versions matched the 7.2 image
listed above. All three tiers passed without retries; all disposable
containers and the RDP network were removed. PowerShell 7.3 is now supported
on Linux, with Windows best effort.

The 7.4 image used its digest-pinned base in the same input table and source
commit `96d1de5`. Its clipboard/RDP package versions matched the 7.2 image.
All three tiers passed without retries; all disposable containers and the
RDP network were removed. PowerShell 7.4 is now supported on Linux, with
Windows best effort. It used CI's Pester 6.2.0 without a tooling deviation.

Both module suites included the verified 1.0.4 package; they are not strict
legacy-runner results. Simulated suites skip three opt-in native cases.
The remaining skips cover Windows clipboard commands/listener and dependency
checks not applicable to the selected asset. Skips are not passes.
Pester 5.7.1 is a tooling deviation because CI's Pester version did not
initialize in the tested Linux PowerShell 7.1.0, 7.2.7, and 7.3.9
configurations; this is not equivalent CI validation. These observations do
not establish behavior for every patch release or platform.

The first 7.1 RDP run and a diagnostic retry exited 1 on session discovery:
xrdp 0.9.12 did not emit the expected success-log wording, although Xorg was
running. Reading the actual Xorg process arguments fixed the harness; the
next RDP run passed with exit 0. Native suites used separate network-disabled
containers and private Xvfb, never the RDP display. RDP used two disposable
containers on an internal network, fresh pinned TLS certificates, no host
mounts or clipboard, and no published ports. All test resources were removed.
RDP fixtures were 21,000 bytes with 4,096-byte blocks, window 1, and no
KlipAround authentication. These are not benchmarks, general RDP certification,
Windows evidence, or distribution/loading approval.

Commands executed for 7.1 (each completed with exit 0, except the two earlier
RDP session-discovery attempts described above):

```powershell
wslc build --file .\Build\LinuxTest.Containerfile --build-arg POWERSHELL_IMAGE=mcr.microsoft.com/powershell:7.1.0-ubuntu-20.04@sha256:4bc3e8a70dc30d0e599c84fafe2c8dd1d172a889092ae15159b4984d3f002dc1 --build-arg PESTER_VERSION=5.7.1 --tag kliparound-linux-pwsh71:local .
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh71:local -PesterVersion 5.7.1 -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh71:local -PesterVersion 5.7.1 -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg -NativeClipboard -ApproveClipboardUse
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxRdpTests.ps1 -Image kliparound-linux-pwsh71:local -ApproveClipboardUse
```

Commands for 7.2 (all exited 0; the same isolation and evidence limits apply):

```powershell
wslc build --file .\Build\LinuxTest.Containerfile --build-arg POWERSHELL_IMAGE=mcr.microsoft.com/powershell:7.2-ubuntu-22.04@sha256:eea5f6742bee136a11c91cb7ebd86dd994f3535ea72e2744be3ab15590b0500b --build-arg PESTER_VERSION=5.7.1 --tag kliparound-linux-pwsh72:local .
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh72:local -PesterVersion 5.7.1 -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh72:local -PesterVersion 5.7.1 -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg -NativeClipboard -ApproveClipboardUse
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxRdpTests.ps1 -Image kliparound-linux-pwsh72:local -ApproveClipboardUse
```

Commands for 7.3 (all exited 0; the same isolation and evidence limits apply):

```powershell
wslc build --file .\Build\LinuxTest.Containerfile --build-arg POWERSHELL_IMAGE=mcr.microsoft.com/powershell:7.3-ubuntu-22.04@sha256:59c5176ca82751f01f8939d9c2a41cc06bcf0fd38b9d0a2eab48318756ca6a55 --build-arg PESTER_VERSION=5.7.1 --tag kliparound-linux-pwsh73:local .
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh73:local -PesterVersion 5.7.1 -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh73:local -PesterVersion 5.7.1 -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg -NativeClipboard -ApproveClipboardUse
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxRdpTests.ps1 -Image kliparound-linux-pwsh73:local -ApproveClipboardUse
```

Commands for 7.4 (all exited 0; the same isolation and evidence limits apply):

```powershell
wslc build --file .\Build\LinuxTest.Containerfile --build-arg POWERSHELL_IMAGE=mcr.microsoft.com/powershell:7.4-ubuntu-22.04@sha256:62300a213a9293916333df2b014cd3a8f22fb0b0b65f2bb446aaf436bcf8c868 --tag kliparound-linux-pwsh74:local .
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh74:local -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh74:local -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg -NativeClipboard -ApproveClipboardUse
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxRdpTests.ps1 -Image kliparound-linux-pwsh74:local -ApproveClipboardUse
```

## Terminal and transport evidence

| Scenario | Status | What is and is not established |
| --- | --- | --- |
| Simulated two-party transfer | Automated coverage | Tests exercise boundary-sized files, both checksums, pipeline/path inputs, replacement, and dropped acknowledgments. Native clipboard calls are replaced for these cases. |
| Windows change listener | Automated coverage | A Windows-only test starts and disposes an operational listener. This does not establish a native end-to-end file transfer. |
| Native Linux clipboard probe and transfer | Verified in isolated configurations | Disposable Linux containers on PowerShell 7.0–7.7 each passed the native probe/round-trip selector (2 passed, 0 failed, 0 skipped); the PowerShell 7.0 clipboard-only result does not establish raw-transfer compatibility. Separate private-Xvfb runs included native transfer on PowerShell 7.1.0, 7.2.7, 7.3.9, 7.4.6, 7.5.0, 7.6.0, and 7.7.0. This is evidence for those configurations, not every Linux desktop. The opt-in flag is not proof of consent or isolation. |
| Native Windows clipboard probe | Verified in two same-session configurations | Windows PowerShell 5.1.26100.10248 and PowerShell 7.7.1 each wrote and read back 4,096 bytes. This does not establish a two-process file transfer or clipboard sharing between sessions. |
| Windows native two-process file transfer | Verified in seven Sandbox configurations | PowerShell 7.1.7, 7.2.24, 7.3.12, 7.4.22, 7.5.13, 7.6.11, and 7.7.1 each passed raw and compressed guest-local transfers. Other Windows desktops are not established by these tests. |
| Clipboard-enabled RDP between endpoints | Verified in fifteen configurations | The eight xrdp configurations above and seven Windows host-to-Sandbox configurations each completed four raw/compressed cases in both directions. The 7.1.7 Sandbox used a 7.7.1 host. Hashes matched. None used KlipAround authentication; these were not benchmarks and do not establish general RDP compatibility. |
| VS Code integrated terminal or PowerShell Integrated Console | No separate certification | Listener fallback is implemented; the record does not establish native end-to-end success for each terminal, extension, or remote-host combination. |
| Offline bootstrap payload | Automated coverage | Tests install/import the embedded payload without fetching module files. The operator accepted this offline evidence for pre-deployment evaluation; it does not establish Gallery installation, which remains a required post-deployment check. |

## Sequential Windows validation (2026-12-21)

The operator authorized Windows Sandbox testing one PowerShell runtime at a
time. Support promotion requires a passing full suite, guest-local native
transfers, and host-to-Sandbox RDP transfers. Skipped tests are not passes;
well-understood cases inapplicable to the environment do not count against
the validation requirement.

| Runtime | Sandbox suite | Guest-local native transfers | Host-to-Sandbox RDP | Runtime and tooling |
| --- | --- | --- | --- | --- |
| 7.5.13 | 261 passed, 0 failed, 20 skipped; unfiltered run. | Raw and compressed transfers passed with matching SHA-256 hashes and expected block encodings. | Both clipboard probes and all four raw/compressed transfers passed in both directions; hashes and encodings matched. | Official portable archive SHA-256 `120B8F0B04F3B3F6E8C351DDBE568BF596CDCA15EEB2ECB7E724060051A36D65`; Pester 6.2.0. |
| 7.4.22 | 261 passed, 0 failed, 20 skipped; unfiltered run. | Raw and compressed transfers passed with matching SHA-256 hashes and expected block encodings. | Both clipboard probes and all four raw/compressed transfers passed in both directions; hashes and encodings matched. | Official portable archive SHA-256 `5F89F51860A1A3B07937945663AFD7CBD44387361FF9985F5758939CB9BD6359`; Pester 6.2.0. |
| 7.3.12 | 261 passed, 0 failed, 20 skipped; unfiltered run. | Raw and compressed transfers passed with matching SHA-256 hashes and expected block encodings. | Both clipboard probes and all four raw/compressed transfers passed in both directions; hashes and encodings matched. | Official portable archive SHA-256 `C515C7C1B5BF1E3B5AA991274E89EA0DAA8E8BD5CA08AD554ADBC514E90005F4`; Pester 5.7.1. |
| 7.2.24 | 261 passed, 0 failed, 20 skipped; unfiltered run. | Raw and compressed transfers passed with matching SHA-256 hashes and expected block encodings. | Both clipboard probes and all four raw/compressed transfers passed in both directions; hashes and encodings matched. | Official portable archive SHA-256 `A1CCB6D8AD52F917470A136C3752AF4465F261BCBE570CF44F52AA69AE6E867E`; Pester 5.7.1. |

PowerShell 7.1.7 passed its unfiltered Sandbox suite with 261 passed, 0 failed,
and 20 inapplicable skips. Guest-local raw and compressed transfers passed.
With a 7.7.1 Windows host, both RDP clipboard probes and all four raw/compressed
transfers passed; endpoint exit codes, SHA-256 hashes, and encodings matched.
The suite used Pester 5.7.1 and the strict legacy runner was not used. The
official portable archive's locally computed SHA-256 was
`09F1E851F8B2DCC660440AAB5E83BB84A082C5CD44A3958B533555580EF80F23`;
its executable had a valid Microsoft signature.

Networking was disabled throughout. Host clipboard redirection was disabled
for the suite and guest-local transfers, then enabled for the separate RDP
run. The RDP test overwrote the host clipboard and did not restore it. The
20 skipped tests per run are not passes; strict legacy-package checks remain
open. Offline distribution evidence is accepted for pre-deployment evaluation;
Gallery installation remains a post-deployment check. CI does not pin Windows
7.1, 7.2, 7.3, 7.4, or 7.5 jobs. The 7.1, 7.2, and 7.3 runs used Pester 5.7.1
rather than CI's Pester 6.2.0.
These results do not establish general RDP compatibility or complete the
compression feature's production gates.

The 7.3 report records counts, not individual skip reasons. From the test
conditions and staged inputs, the 20 skips are inferred to be 18 Linux-only
cases and two dependency-conflict cases whose selected runtime asset has no
packaged `System.Memory.dll`. The operator accepted these as inapplicable to
the tested Windows/runtime configuration, so they do not count against the
validation requirement. They are not passing tests or individual result evidence.
A separate Windows host run on PowerShell 7.3.12 with Pester 5.7.1 reported
261 passed, 0 failed, and the same 20 skips; its individual test names match
that breakdown. This does not replace per-test results from the Sandbox.

The 7.2 Sandbox report likewise records only counts. Its 20 skips are inferred
from the test conditions and staged inputs to have the same inapplicable
breakdown. A separate Windows host run with PowerShell 7.2.24 and Pester 5.7.1
reported 261 passed, 0 failed, and those same 20 individually identified
skips. The verified 1.0.4 package was staged; no missing-package skips were
reported in the host run. This does not replace Sandbox per-test results.

The 7.1 Sandbox NUnit report identifies all 20 skips: 18 Linux-only cases and
two dependency-conflict cases inapplicable because its selected `net5.0` asset
has no packaged `System.Memory.dll`. The verified 1.0.4 package was staged.
These skips are not passes and do not count against this Windows validation.
Pester 6.2.0 failed to import on the tested Windows 7.1.7 host with `Unable to
find type [PesterConfiguration]`. An initial RDP attempt failed because the
runner serialized encoding evidence incorrectly; a retry after the runner fix
passed. The later same-version attempt was interrupted and is not passing
evidence. The archive hash above was computed locally; a published checksum
was not available in the release assets.

On PowerShell 7.3.12 for Windows, an initial Sandbox attempt failed during Pester
6.2.0 initialization, before the module suite or native transfers ran. A
separate fresh-process import reproduced `Unable to find type
[PesterConfiguration]`. Pester 5.7.1 imported on the same host runtime;
that import alone was not a passing suite or Windows support evidence. Later
runs with Pester 5.7.1 produced the results above. Initial native and RDP
attempts failed in runner endpoint handling and are not passing evidence.

Obtain explicit operator approval before any native clipboard test. The Linux
test gate does not enforce approval or isolate the display. See the
[contributor instructions](../CONTRIBUTING.md#simulated-versus-native-testing)
for the isolation and cleanup procedure. The Sandbox results do not establish
native two-process behavior on other Windows desktops. RDP evidence covers
only the listed configurations and does not establish general compatibility.

## Recorded 1.0.1 release validation

Recorded during the 2026-11-19 release session (Pacific time; 2026-11-20 UTC).
This is historical evidence, not a fresh execution of those tests for later
documentation changes.

* Source commit: `21155c252e9bf49fb08f56ccc14f897b79af0b7c`.
* Version tag: `1.0.1`, resolving to that commit.
* Published archive: `KlipAround.1.0.1.nupkg`.
* Download method: `Save-PSResource` from PSGallery, with a pre-created
  destination directory.
* Published and retained candidate archives had identical SHA-256:
  `4ACAB3867070A34B57179C1143BD8D658074221B637BDE7F67DBD52BA4588429`.
* Isolated extraction and normal saved-module layout imported successfully;
  exports, aliases, help, and package metadata were checked.
* The earlier verification recorded no analyzer errors and one existing
  unused-variable warning.

| Published-package test runtime | Passed | Failed | Skipped | Exit code |
| --- | ---: | ---: | ---: | ---: |
| PowerShell 7.7.0 on Windows | 59 | 0 | 5 | 0 |
| Windows PowerShell 5.1 | 58 | 0 | 6 | 0 |

The initial Windows PowerShell test attempt could not discover Pester; a
retry using the existing Pester 6.2.0 manifest by explicit path passed. The
counts above are the successful reruns, not evidence that setup never failed.
The historical summary did not retain an itemized explanation for every skip;
none should be counted as a pass.

[CI run 44669216687](https://github.com/Synchronos/KlipAround/actions/runs/44669216687)
ran against the same source commit. All three matrix jobs succeeded:

* Windows Server 2022 with Windows PowerShell.
* Windows Server 2022 with PowerShell 7.
* Ubuntu 24.04 with PowerShell 7.

The run began at `2026-11-20T03:39:35Z`. Linux evidence is source-checkout CI,
not a Linux execution of the downloaded Gallery archive. Native Linux
clipboard tests were not enabled, and real clipboard/RDP transfers were not
exercised in the recorded package validation.

### Retained published archives

| Version | SHA-256 |
| --- | --- |
| 1.0.0 | `083811154A1D4F5A40B9577C566B9E6908A69225504BF0CB161BF971027C10A7` |
| 1.0.1 | `4ACAB3867070A34B57179C1143BD8D658074221B637BDE7F67DBD52BA4588429` |

The local retained hashes and CI result were rechecked while writing this
record. That check did not redownload packages, rerun runtime tests, alter
Gallery listings, or access the clipboard.

## Adding validation evidence

Use the [contributor commands](../CONTRIBUTING.md#run-the-existing-checks) for
automated checks and the [release checklist](releasing.md) for publication
verification. Add a dated record rather than replacing an older result with
a broader unsupported claim.

For native transport testing, use disposable non-sensitive source files and
isolated destination folders. Explicitly authorize clipboard overwrite before
running probes or tests. Record:

* Exact module version, source commit, and archive hash if testing a package.
* Date with time zone, OS/runtime versions on both endpoints, terminal types,
  desktop/display type, redirection product/settings, and endpoint topology.
* Exact sanitized commands, file sizes (including empty and block-boundary
  cases), algorithms, overwrite policy, and whether listener fallback occurred.
* Destination length and independent SHA-256 comparison to the source,
  completion/error outcomes, and any partial-file residue.
* Automated command exit codes and passed/failed/skipped counts; reasons for
  skips or unavailable transport paths.

Do not include credentials, personal metadata, raw envelopes, or private
filesystem paths. A benchmark is environment-specific evidence, not a
universal throughput or maximum-file-size guarantee.
