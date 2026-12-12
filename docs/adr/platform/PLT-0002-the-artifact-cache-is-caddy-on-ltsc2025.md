# PLT-0002: The artifact cache is Caddy on ltsc2025

**Date:** 2026-12-12
**Status:** Accepted
**Supersedes:** —
**Superseded by:** —

## Context

Builds on the runner host download the same release archives again and again. windows-nano-demos added a caching HTTPS proxy beside the runners ([its ADR 0014](../history/0014-artifact-cache-with-caddy-on-ltsc2025.md), imported with its history). The RunnerFleet module starts it on a fixed address on the fleet's network when `Cache.Enabled` is set.

## Decision

- The artifact cache is Caddy, built with `xcaddy` and the cache handler with its simple file-system storage, on `zippy1981/nanoserver-base:ltsc2025`.
- It is built for ltsc2025 only. The fleet runs it process-isolated on the host, beside runners of any version.
- Its behaviour, the scripts that read its entries (`Get-ArtifactCacheEntry.ps1`, `Measure-ArtifactCache.ps1`), and the fixtures their tests use are those of ADR 0014. This record moves that decision here unchanged.

## Alternatives Considered

### A cache per runner

- Pros: nothing shared.
- Cons: every runner downloads everything once, and the host's disk holds several copies.
- Rejected because: ADR 0014 chose one shared cache for the whole host.

## Consequences

- The image's tags are `ltsc2025` only. Another version is a new decision.
