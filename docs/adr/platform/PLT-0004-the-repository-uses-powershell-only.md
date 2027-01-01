# PLT-0004: The repository uses PowerShell only

**Date:** 2026-12-12
**Status:** Accepted
**Supersedes:** —
**Superseded by:** —
**Amended by:** [OP-0004](../operational/OP-0004-the-shared-adr-governance-action-checks-adrs.md), as to the ADR validator

## Context

The images came from a repository whose image refresh, version checks and convention tests are Python, sized for 30 images. kothar-hq/windows-runner-fleet went PowerShell-only (its PLT-0004), and zippy1981/windows-nano-baseimages publishes with PowerShell (`Publish-Image.ps1`, `Get-RegistryImageLabel.ps1`).

## Decision

- CI tooling, tests and scripts are PowerShell 7, tested with Pester and checked with PSScriptAnalyzer.
- The ADR validator is `scripts/Test-Adr.ps1`, a port of the template's `validate-adrs.py`, as in windows-runner-fleet.
- Publishing reuses baseimages' PowerShell scripts, not the demos' Python image refresh.

## Alternatives Considered

### Copy the demos' Python tooling

- Pros: less to write.
- Cons: a second language, and machinery built for many images.
- Rejected because: two images don't need it, and the organization's other repositories are PowerShell.

## Consequences

- The artifact cache's Python tests in windows-nano-demos are ported to Pester.
- Contributors need PowerShell 7 and Pester, not Python.
