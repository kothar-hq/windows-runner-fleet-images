# AGENTS

This repository is Claude-first and multi-agent compatible.

## Canonical sources

- `.claude/agents/` - canonical agent definitions.
- `.claude/skills/` - canonical skills.
- `docs/adr/` - decision records.
- `plans/` - implementation plans.

If `.opencode/` or `.agents/` adapters exist, they must be generated from or kept
in sync with `.claude/`.

## Global rules

- Plan before non-trivial work; write plans under `plans/`.
- Significant decisions require ADRs under `docs/adr/`.
- ADRs on `main` are immutable except supersession metadata (`Status`,
  `Superseded by`) and only when moving to `Superseded`.
- Markdown must pass markdownlint with repo config; do not disable rules to pass.
- No secrets in code, logs, or commits.
- Never run destructive infra commands (`terraform apply/destroy`, publish,
  production deploy) without explicit user confirmation.

## This repository

- **What it is:** the RunnerFleet images, `images/gh-runner/` and `images/artifact-cache/`, published as `zippy1981/windows-nano-gh-runner` and `zippy1981/windows-nano-artifact-cache` ([OP-0002](docs/adr/operational/OP-0002-publishing-and-tags.md)).
- **PowerShell only** ([PLT-0004](docs/adr/platform/PLT-0004-the-repository-uses-powershell-only.md)): scripts and tests are PowerShell 7 with Pester and PSScriptAnalyzer.
- **Dockerfiles** follow [PLT-0001](docs/adr/platform/PLT-0001-images-build-on-zippy1981-nanoserver-base.md): `ARG WINDOWS_VERSION=2025`, `ARG BASE_IMAGE=zippy1981/nanoserver-base:...`, last stage `FROM ${BASE_IMAGE}`, and never pipe a download into `tar`.
- **Builds** use `docker build --memory 4g`; Hyper-V's 1 GB default hangs them.
- **Self-hosted jobs** run on kothar-hq organization runners labelled `kothar-windows` ([SEC-0001](docs/adr/security/SEC-0001-security-model.md)): every one has the fork guard, a timeout, and the stale CI image sweep. The Docker host is shared: never `docker ... prune`, and clean up only what you created.
- **Line endings:** `.ps1`, `.psm1`, `.psd1`, `.cmd` and `.bat` are CRLF; everything else is LF.

## Skill rules

- One job per skill; sharp trigger description.
- Keep `SKILL.md` small (< ~200 lines); move detail to `references/` or `scripts/`.
- Prefer home-grown and widely adopted big-name skills; pin external versions.
