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
make lint   # markdownlint
make test   # Pester, with code coverage (scripts/Invoke-Tests.ps1)
```

The repository uses PowerShell only ([PLT-0004](docs/adr/platform/PLT-0004-the-repository-uses-powershell-only.md)). Decisions are in [`docs/adr/`](docs/adr/README.md), checked by the shared [adr-governance](https://github.com/kothar-hq/adr-governance) action; `make adr-validate` runs it from a clone next to this repository.

## Getting Started

1. Setup docker on windows to run **Windows Containers**.

> Install-Module -Name RunnerFleet

Create a configuration pds1 and run the cmdlets in the modules. I will document this better in coming days.

## Why?

I started building a lot of windows nano containers. Enough to start Kothar Headquarters. I didn't want to run out of minutes. I turned my laptop into a host for build agents as a results. Managing these fleets became a big deal and a bunch of PowerShell scripts. It made sense to turn this into a module. I published it. I moved it to its own repo. I was still running these images out of a repo of demo images. I moved them here.

## Am I using AI here?

Yes, all of Kothar Headquarters makes heavy use of Claude. Especially the CI/CD. That being said, I have written nano containers, powershell modules, docker compose files, github action runners, pester tests, etc from scratch. I know what I'm doing here. Nothing in this or any other repo in this org is "magic" I couldn't explain to someone or produce myself given enough time.

## Why should you use this?

Do you need windows build agents for your github repo? This has been pretty well battle tested on my laptop. You can decide the fleet size and agents wont run if you lack disk space. My laptop still runs out of space, but I am working on that. Don't use these images directly. You can if you want, but honestly they are not special on their own for windows images with github action runner.

## Future directions

Eventually you will be able to setup dockerd.exe as a service from here, create a group with the ability to restart the docker service, and have even more.
