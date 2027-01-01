.PHONY: lint lint-md lint-md-fix adr-validate test

lint: lint-md

lint-md:
	npm ci --ignore-scripts --no-audit --no-fund --prefix tools/markdownlint && tools/markdownlint/node_modules/.bin/markdownlint --dot '**/*.md'

lint-md-fix:
	npm ci --ignore-scripts --no-audit --no-fund --prefix tools/markdownlint && tools/markdownlint/node_modules/.bin/markdownlint --dot --fix '**/*.md'

# Needs a clone of https://github.com/kothar-hq/adr-governance, next to this one unless ADR_GOVERNANCE says otherwise.
# CI runs the version that .github/workflows/adr-governance.yml pins.
ADR_GOVERNANCE ?= ../adr-governance
adr-validate:
	pwsh -NoProfile -File $(ADR_GOVERNANCE)/scripts/Test-Adr.ps1 -IgnoreFolder templates,history

test:
	pwsh -NoProfile -File scripts/Invoke-Tests.ps1

