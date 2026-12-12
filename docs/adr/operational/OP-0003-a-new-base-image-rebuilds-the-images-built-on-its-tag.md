# OP-0003: A new base image rebuilds the images built on its tag

**Date:** 2026-12-12
**Status:** Accepted
**Supersedes:** —
**Superseded by:** —

## Context

A new `zippy1981/nanoserver-base` (a Windows patch, a PowerShell release, a tool update) should reach the images built on it quickly, but only those images. The base publishes several tags (`ltsc<ver>`, `-pwsh`, `-pwshlts`, `-wow64` and version tags), and each image here builds on one or two of them.

## Decision

- windows-nano-baseimages sends a `nanoserver-base-published` repository dispatch after it publishes, naming the tags it pushed in `client_payload[tags]`.
- The build workflows read each image leg's base tags from its Dockerfile, with `WINDOWS_VERSION` substituted. A leg rebuilds when one of its base tags was pushed **and** that tag's digest differs from the `base.digest` label on the leg's published image.
- A daily scheduled check compares digests for every leg without the tag filter, so a missed dispatch, or a base published by hand, is still picked up.
- A manual run can force a rebuild of every leg, or of the legs named.
- A rebuild runs the same build, smoke test and publish as a merge ([OP-0002](OP-0002-publishing-and-tags.md)).

## Alternatives Considered

### Rebuild everything on any dispatch

- Pros: simplest.
- Cons: a `-pwsh` (PowerShell 7.7) publish would rebuild images that use `-pwshlts`, on a shared host with a small disk.
- Rejected because: the dispatch can say what changed, and the digest comparison makes the rebuild exact.

### Poll only

- Pros: no cross-repository token.
- Cons: a new base waits for the next poll.
- Rejected because: the schedule stays as the fallback, and the dispatch makes the normal case fast.

## Consequences

- baseimages needs a fine-grained token that can dispatch to this repository, `RUNNER_IMAGES_DISPATCH_TOKEN`, in its publishing environment.
