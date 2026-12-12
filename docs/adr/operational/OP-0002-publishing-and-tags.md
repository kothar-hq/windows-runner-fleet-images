# OP-0002: Publishing and tags

**Date:** 2026-12-12
**Status:** Accepted
**Supersedes:** —
**Superseded by:** —

## Context

The images are published to Docker Hub as `zippy1981/windows-nano-gh-runner` and `zippy1981/windows-nano-artifact-cache`, which windows-nano-demos and the RunnerFleet module's documentation pull. windows-nano-demos published them only from `main` ([its ADR 0006](https://github.com/zippy1981/windows-nano-demos/blob/main/docs/adr/0006-publish-to-docker-hub-only-from-main-via-scheduled-workflow.md)), with its tagging scheme ([ADR 0005](https://github.com/zippy1981/windows-nano-demos/blob/main/docs/adr/0005-tagging-scheme-for-windows-images.md)).

## Decision

- The Docker Hub names stay the same, so no consumer changes.
- Tags, for each Windows version: `:<ver>` (moving), `:<ver>-<os-build>`, `:<ver>-YYYY-MM` and `:<ver>-<os-build>-<sha7>` (immutable).
- Only `main` publishes, from the `Docker Hub zippy1981` environment, which only protected branches can use. Pull requests build and test, and never publish.
- A publish adds the OCI labels, including `org.opencontainers.image.source` (this repository), `revision` and `base.digest`. A build whose published labels already match its source revision and base digest publishes nothing.
- The runner image is built for ltsc2019, ltsc2022 and ltsc2025; the artifact cache for ltsc2025 ([PLT-0002](../platform/PLT-0002-the-artifact-cache-is-caddy-on-ltsc2025.md)).

## Alternatives Considered

### A new Docker Hub namespace

- Pros: the names would match the organization.
- Cons: every consumer changes, and the old names need a deprecation period.
- Rejected because: the names already work, and nothing gains from moving them.

## Consequences

- The `image.source` label of new publishes names this repository, not windows-nano-demos.
