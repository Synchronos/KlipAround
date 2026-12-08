# Security policy

## Supported versions

Security fixes target the latest release published to the PowerShell Gallery.
Older versions are not separately maintained.

## Reporting a vulnerability

Do not include exploit details, credentials, `-AuthKey` values, raw clipboard
envelopes, or file contents in a public issue.

Open a [GitHub issue](https://github.com/Synchronos/KlipAround/issues/new)
titled "Security contact request" that describes only the affected area, and
ask the maintainer for a private channel. GitHub private vulnerability
reporting is not currently enabled for this repository.

Please include the module version, PowerShell version, and operating system.
Reports are handled on a best-effort basis; no response time is guaranteed.

## Security model

Read the [security and trust](docs/architecture.md#security-and-trust) section
and the [authenticated mode](docs/protocol-v2.md#authenticated-mode--authkey)
reference before reporting. In particular:

* Clipboard traffic is readable and replaceable by any actor with clipboard
  access. Base64 and checksums provide neither confidentiality nor
  authentication.
* `-AuthKey` adds HMAC-SHA256 signatures and nonce binding but is optional and
  does not encrypt content.
* A generated bootstrap script is executable code; its embedded SHA-256 check
  detects corruption, not a malicious author.
* `-Debug` output can include file contents and host metadata.

Behavior documented there as a limitation is not by itself a vulnerability;
bypasses of documented validation, path-safety, overwrite, or authentication
protections are.
