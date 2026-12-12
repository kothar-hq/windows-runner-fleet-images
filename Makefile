.PHONY: lint lint-md lint-md-fix adr-validate test

lint: lint-md adr-validate

lint-md:
	npx -y markdownlint-cli@0.50.0 --dot '**/*.md'

lint-md-fix:
	npx -y markdownlint-cli@0.50.0 --dot --fix '**/*.md'

adr-validate:
	pwsh -NoProfile -File scripts/Test-Adr.ps1

test:
	pwsh -NoProfile -Command "Invoke-Pester -Path ./tests -CI"

