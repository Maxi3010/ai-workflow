# Tests für das ai-workflow-Setup.  Benötigt: bats, tmux, git (shellcheck optional)
#   make test              alles
#   make test-unit         Funktionen einzeln (schnell, ohne tmux)
#   make test-integration  Cockpit in echtem tmux + Setup-Skript in Sandbox
#   make test-checks       Einzelprüfungen: Konfig, Doku, Lint, Wasserzeichen
#   make hooks             Git-Hooks (Wasserzeichen, KI-Identität) aktivieren

BATS ?= bats

.PHONY: test test-unit test-integration test-checks hooks

test: test-checks test-unit test-integration

test-unit:
	$(BATS) tests/unit

test-integration:
	$(BATS) tests/integration

test-checks:
	$(BATS) tests/checks

hooks:
	git config core.hooksPath .githooks
	@echo "commit-msg- und pre-commit-Hook aktiv."
