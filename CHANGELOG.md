# Changelog

Dated changes to the images and how they are built. Image tags are described in [OP-0002](docs/adr/operational/OP-0002-publishing-and-tags.md).

## 2026-12-13

- The runner image moves to Actions runner 2.339.0, which ships System.Text.Json 10.0.16 (GHSA-mr7c-36pq-2g89), and MinGit 2.56.1.2 (CVE-2026-111760), with their SHA-256s from the upstream releases. `Scan binaries` flagged both on main.

## Unreleased

- Images build and test on the kothar-hq organization runners, and main publishes them to Docker Hub with the tags OP-0002 defines (the workflows and scripts/Publish-Image.ps1).

## 2026-12-12

- The runner image checks the SHA-256 of the docker CLI, MinGit and the Actions runner before unpacking them, and the artifact cache checks the Go zip. Before, only their versions were pinned.
- The runner image (`zippy1981/windows-nano-gh-runner`) and the artifact cache (`zippy1981/windows-nano-artifact-cache`) moved here from zippy1981/windows-nano-demos, with their history. The images are unchanged; publishing from this repository starts with its build workflows.
