---
status: accepted
---

# Use the tagged GitHub release-notes page in package metadata

## Context and Problem Statement

[ADR 0012](0012-publish-versioned-documentation-and-provenance.md) records a
raw URL for the tagged release notes. The project later changed the manifest
and package metadata to use the GitHub page for the file at the release tag.
The commit `24cae2e` records that change for version 1.0.2. The maintainer
subsequently confirmed that the change was made for human readability.
Version 1.0.4 retains the page URL.

## Considered Options

* The previously used raw URL for the tagged release notes.
* The GitHub page for the tagged release notes.

## Decision Outcome

Chosen option: the GitHub page for `RELEASE-NOTES.md` at the version tag,
because it is easier for people to read. The manifest's `ReleaseNotes` value
points to that page, and the package builder copies it into the nuspec. This
updates only the release-notes URL detail in ADR 0012; its other decisions
remain in effect. It does not change published packages or release tags.

### Consequences

* The link opens the tagged file's GitHub page rather than raw file content.
* The tag and GitHub page must remain available. Package metadata tests do not
  establish how the Gallery renders the link.

### Confirmation

See the [manifest](../../KlipAround.psd1), [package builder](../../Build/New-KlipAroundPackage.ps1),
[package tests](../../Build/New-KlipAroundPackage.Tests.ps1), and
[release checklist](../releasing.md). Confirm the tag and page are correct
and reachable, and inspect Gallery rendering during release verification.
