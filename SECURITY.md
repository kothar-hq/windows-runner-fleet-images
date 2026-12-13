# Security policy

## Supported versions

Only the images currently published under each moving tag (`:2019`, `:2022`, `:2025`) get fixes. Rebuild or pull again to pick them up.

## Reporting a vulnerability

Report it privately through [GitHub's private vulnerability reporting](https://github.com/kothar-hq/windows-runner-fleet-images/security/advisories/new). Please don't open a public issue.

## What the images do on a host

- **The runner image** runs GitHub Actions jobs with the host's Docker pipe mounted. **Access to the Docker pipe is administrator access to the host**, for every job the runner takes. Attach it only to repositories whose workflows you trust, with fork pull requests requiring approval and a fork guard on every job.
- **The artifact cache** is a caching HTTPS proxy. It stores what builds download through it, on the host, and serves it to anything on the fleet's network.

## How this repository is kept safe

[SEC-0001](docs/adr/security/SEC-0001-security-model.md) records the model:

- builds run on organization runners that only workflows naming the `kothar-windows` label use, and fork pull requests need a maintainer's approval to run;
- publishing secrets are only available to `main`;
- every action is pinned to a commit, and every download in a Dockerfile to a version;
- the source is scanned with zizmor, gitleaks (the whole history) and dependency review on every pull request and weekly.
