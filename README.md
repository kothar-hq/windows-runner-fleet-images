# windows-runner-fleet-images

Windows container images for [RunnerFleet](https://github.com/kothar-hq/windows-runner-fleet), the PowerShell module that runs self-hosted GitHub Actions runners in Windows containers on one host:

| Image | Docker Hub | Windows | What it is |
| --- | --- | --- | --- |
| [`images/gh-runner/`](images/gh-runner/) | [`zippy1981/windows-nano-gh-runner`](https://hub.docker.com/r/zippy1981/windows-nano-gh-runner) | ltsc2019, ltsc2022, ltsc2025 | A GitHub Actions runner on Nano Server, with PowerShell, MinGit and the docker CLI. Jobs build on the host's Docker engine through its named pipe. |
| [`images/artifact-cache/`](images/artifact-cache/) | [`zippy1981/windows-nano-artifact-cache`](https://hub.docker.com/r/zippy1981/windows-nano-artifact-cache) | ltsc2025 | A Caddy caching proxy that runs beside the runners, so builds download pinned artifacts once. |

Both build on [`zippy1981/nanoserver-base`](https://github.com/zippy1981/windows-nano-baseimages) ([PLT-0001](docs/adr/platform/PLT-0001-images-build-on-zippy1981-nanoserver-base.md)). They moved here, with their history, from [zippy1981/windows-nano-demos](https://github.com/zippy1981/windows-nano-demos), and keep their Docker Hub names and tags ([OP-0002](docs/adr/operational/OP-0002-publishing-and-tags.md)).

Released under the [MIT licence](LICENSE). Report security problems as [SECURITY.md](SECURITY.md) says.

## Read this first: security

The runner image gives every job **the host's Docker pipe, which is administrator access to the host**. Never attach these runners to a public repository that takes pull requests from forks unless fork pull requests need a maintainer's approval to run, and every job has a fork guard. This repository's own builds run on kothar-hq organization runners; [SEC-0001](docs/adr/security/SEC-0001-security-model.md) records how that is kept safe.

## The runner image's contract

RunnerFleet starts the runner image with these settings; another tool can do the same.

- `RUNNER_URL`, `RUNNER_TOKEN` (a registration token, needed only the first time), `RUNNER_NAME`, `RUNNER_LABELS` (comma-separated) and `RUNNER_GROUP` (organizations only);
- `RUNNER_COUNT` (1 to 16 runners per container), `RUNNER_WORKDIR`, `RUNNER_EPHEMERAL`, `RUNNER_DISABLE_UPDATE` and `RUNNER_NO_DEFAULT_LABELS` ([PLT-0003](docs/adr/platform/PLT-0003-a-runner-container-can-run-several-runners.md));
- the job-started hook, which fails a job before its first step when the host's Docker drive has less than `FLEET_MIN_FREE_GB` free, and warns below `FLEET_WARN_FREE_GB`, read from a `disk-probe` volume.

[`images/gh-runner/README.md`](images/gh-runner/README.md) has the details.

## Development

```sh
make lint   # markdownlint and the ADR validator (scripts/Test-Adr.ps1)
make test   # Pester, with code coverage (scripts/Invoke-Tests.ps1)
```

The repository uses PowerShell only ([PLT-0004](docs/adr/platform/PLT-0004-the-repository-uses-powershell-only.md)). Decisions are in [`docs/adr/`](docs/adr/README.md).
