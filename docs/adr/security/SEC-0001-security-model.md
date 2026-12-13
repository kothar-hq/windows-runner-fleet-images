# SEC-0001: Security model

**Date:** 2026-12-12
**Status:** Accepted
**Supersedes:** —
**Superseded by:** —

## Context

This repository is public, and its image builds run on self-hosted runners on a shared Windows host: kothar-hq organization runners that drive the host's Docker engine through its named pipe. **Docker pipe access is administrator access to the host.** The organization's runners are open to every kothar-hq repository, and on GitHub Free they live in the organization's Default runner group. A pull request from a fork can change a workflow file, so a fork guard inside a job can't stop a fork from naming the self-hosted labels.

## Decision

- **Approval for every outside contributor.** The organization requires approval for workflow runs from all outside collaborators, so no fork pull request runs a workflow in any kothar-hq repository until a maintainer has read it.
- **A label only these workflows name.** The runners carry `kothar-windows`, and only workflows meant for this host use it. Other kothar-hq repositories, including windows-runner-fleet, never name it.
- **Every self-hosted job** has the fork guard (`github.event.pull_request.head.repo.full_name == github.repository`) and a timeout, and starts by removing the CI images its own runs left more than 12 hours ago. Nothing ever runs `docker ... prune`.
- **Publishing secrets** live only in the `Docker Hub zippy1981` environment, which only protected branches can use, so pull requests never see them.
- **Scanning:** the source with zizmor, gitleaks (the whole history) and dependency review on every pull request and weekly; CodeQL and Scorecard; the pinned binaries and the published images with Grype. Findings go to code scanning. A new scan reports for a week before it can fail a build, and every ignore in `.grype.yaml` names its evidence.
- **Pinned downloads and actions:** every download in a Dockerfile has a pinned version, and every action is pinned to a commit.

## Alternatives Considered

### GitHub-hosted runners only

- Pros: no self-hosted runner reachable from a public repository.
- Cons: no ltsc2019 builds, no cached layers, and slower builds that pull the base every time.
- Rejected because: the owner chose the host's runners, with the controls above.

### A runner group limited to this repository

- Pros: other repositories couldn't target the runners.
- Cons: extra runner groups need a paid plan.
- Rejected because: the organization is on GitHub Free, and the owner wants the runners open to every kothar-hq repository.

## Consequences

- The organization setting is the main control. Going back to approval for first-time contributors only would expose the host, and needs a new decision.
- A maintainer approving a fork's workflow run must read its workflow changes first.
