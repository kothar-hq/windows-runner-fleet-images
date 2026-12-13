# RunnerFleet.psm1

Windows images for [RunnerFleet]()https://www.powershellgallery.com/packages/RunnerFleet.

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

Eventually you will be able to setup dockerd.exe as a service from here, create a group with read access to [VSS](https://learn.microsoft.com/en-us/windows-server/storage/file-server/volume-shadow-copy-service), and the ability to restart the docker service, and have even more.
