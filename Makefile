.PHONY: lint lint-md lint-md-fix adr-validate test

lint: lint-md adr-validate

lint-md:
	npm ci --ignore-scripts --no-audit --no-fund --prefix tools/markdownlint && tools/markdownlint/node_modules/.bin/markdownlint --dot '**/*.md'

lint-md-fix:
	npm ci --ignore-scripts --no-audit --no-fund --prefix tools/markdownlint && tools/markdownlint/node_modules/.bin/markdownlint --dot --fix '**/*.md'

adr-validate:
	pwsh -NoProfile -File scripts/Test-Adr.ps1

test:
	pwsh -NoProfile -Command "Invoke-Pester -Path ./tests -CI"

