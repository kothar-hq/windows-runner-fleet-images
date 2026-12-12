# PLT-0003: A runner container can run several runners

**Date:** 2026-12-12
**Status:** Accepted
**Supersedes:** —
**Superseded by:** —

## Context

A GitHub Actions runner takes one job at a time. windows-nano-demos let one container run several runners and reach more registration settings ([its ADR 0019](../history/0019-a-runner-container-can-run-several-runners.md), imported with its history). The RunnerFleet module's `Runner.PerContainer` sets it ([windows-runner-fleet PLT-0003](https://github.com/kothar-hq/windows-runner-fleet/blob/main/docs/adr/platform/PLT-0003-several-runners-per-container-are-drained-as-one-unit-and-verified-after-start.md)).

## Decision

- The runner image keeps the contract of ADR 0019: `RUNNER_COUNT` (1 to 16) runners per container, named `<name>`, `<name>-2` and so on, with a supervisor that restarts a runner that exits, and `RUNNER_GROUP`, `RUNNER_WORKDIR`, `RUNNER_EPHEMERAL`, `RUNNER_DISABLE_UPDATE` and `RUNNER_NO_DEFAULT_LABELS`.
- The rest of the contract stays as the module documents it: `RUNNER_URL`, `RUNNER_TOKEN`, `RUNNER_NAME`, `RUNNER_LABELS`, the `job-started.ps1` disk hook (`FLEET_MIN_FREE_GB`, `FLEET_WARN_FREE_GB`) and the `disk-probe` volume.
- A change to the contract changes this record and the module's README together, and the image's README says which change added what.

## Alternatives Considered

### One runner per container only

- Pros: simpler.
- Cons: more containers for more jobs, and the module's setting would have nothing to drive.
- Rejected because: ADR 0019 shipped it, and the module relies on it.

## Consequences

- Stopping a container stops every runner in it; the module drains them as one unit.
