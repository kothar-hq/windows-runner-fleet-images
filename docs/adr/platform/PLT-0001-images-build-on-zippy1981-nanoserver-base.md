# PLT-0001: Images build on zippy1981/nanoserver-base

**Date:** 2026-12-12
**Status:** Accepted
**Supersedes:** —
**Superseded by:** —

## Context

The runner image and the artifact cache came from zippy1981/windows-nano-demos, where every Nano Server image builds on `zippy1981/nanoserver-base` ([its ADR 0017](https://github.com/zippy1981/windows-nano-demos/blob/main/docs/adr/0017-nano-server-images-build-on-zippy1981-nanoserver-base.md)). That base already has bsdtar, `jq`, `curl`, Microsoft Edit and the Visual C++ runtime, and comes with PowerShell in `-pwsh` (newest stable) and `-pwshlts` (PowerShell's LTS line) variants. PowerShell 7.7 can't start a nested `pwsh` on Nano Server when `PSModulePath` is set ([PowerShell#28635](https://github.com/PowerShell/PowerShell/issues/28635)), and the runner's entrypoint sets it.

## Decision

- Every Dockerfile starts with `ARG WINDOWS_VERSION=2025` and `ARG BASE_IMAGE=zippy1981/nanoserver-base:ltsc${WINDOWS_VERSION}` (with `-pwshlts` for an image that runs PowerShell), and its last stage is `FROM ${BASE_IMAGE}`.
- The runner image uses `-pwshlts`: its jobs start nested `pwsh` processes, which 7.7 breaks.
- Build and fetch stages default to `zippy1981/nanoserver-base:ltsc${WINDOWS_VERSION}-pwshlts`. A Server Core stage is only for harvesting system files, running installers, or something proven not to work on Nano Server, with a `Server Core needed:` comment above its `FROM`.
- Images don't add what the base already has, and smoke tests cover only what each image adds.
- Downloads go to a file, then `tar -xf <file>`. Never pipe a download into `tar`: libarchive on Windows silently drops the start of a zip read from a pipe ([windows-nano-baseimages#8](https://github.com/zippy1981/windows-nano-baseimages/issues/8)).

## Alternatives Considered

### Microsoft's nanoserver image

- Pros: one less dependency.
- Cons: every image would add the same tools, and PowerShell, itself.
- Rejected because: the base exists so images don't repeat that work, and its scans cover those tools once.

## Consequences

- A new base image is a reason to rebuild ([OP-0003](../operational/OP-0003-a-new-base-image-rebuilds-the-images-built-on-its-tag.md)).
- Moving the runner off `-pwshlts` waits for a fix to PowerShell#28635.
