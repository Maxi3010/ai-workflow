#!/usr/bin/env bats
# Integrationstests: setup/02-wsl.sh läuft in einer Sandbox mit eigenem $HOME.
# apt-get, curl, sudo, claude, codex und gh sind Attrappen – es wird nichts installiert.

load ../helpers

setup() {
  sandbox_setup
  # Repo-Kopie, damit 'git config core.hooksPath' nicht das echte Repo verändert
  cp -r "$REPO_ROOT" "$SANDBOX/ai-workflow"
  rm -rf "$SANDBOX/ai-workflow/.git"
  git -C "$SANDBOX/ai-workflow" init -q
  SETUP="$SANDBOX/ai-workflow/setup/02-wsl.sh"
}

teardown() { sandbox_teardown; }

@test "setup: läuft ohne Fehler durch" {
  run bash "$SETUP"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Fertig"* ]]
}

@test "setup: verlinkt alle Konfigurationsdateien" {
  bash "$SETUP" >/dev/null
  local R="$SANDBOX/ai-workflow"
  [ "$(readlink "$HOME/.tmux.conf")" = "$R/config/tmux.conf" ]
  [ "$(readlink "$HOME/.claude/settings.json")" = "$R/config/settings.json" ]
  [ "$(readlink "$HOME/.claude/CLAUDE.md")" = "$R/config/CLAUDE.md" ]
  [ "$(readlink "$HOME/.codex/AGENTS.md")" = "$R/config/CLAUDE.md" ]
  [ "$(readlink "$HOME/.local/bin/ai")" = "$R/bin/ai" ]
  local f
  for f in "$R"/config/agents/*.md; do
    [ "$(readlink "$HOME/.claude/agents/$(basename "$f")")" = "$f" ]
  done
}

@test "setup: Claude und Codex teilen sich dieselbe Regeldatei" {
  bash "$SETUP" >/dev/null
  [ "$(readlink -f "$HOME/.claude/CLAUDE.md")" = "$(readlink -f "$HOME/.codex/AGENTS.md")" ]
}

@test "setup: zweiter Lauf ist idempotent (keine neuen Backups)" {
  bash "$SETUP" >/dev/null
  run bash "$SETUP"
  [ "$status" -eq 0 ]
  [[ "$output" == *"bereits verlinkt"* ]]
  [ -z "$(find "$HOME" -name '*.bak-*')" ]
}

@test "setup: bestehende Dateien werden gesichert, nicht überschrieben" {
  echo "meine alte config" > "$HOME/.tmux.conf"
  bash "$SETUP" >/dev/null
  local backup
  backup="$(find "$HOME" -maxdepth 1 -name '.tmux.conf.bak-*')"
  [ -n "$backup" ]
  grep -q "meine alte config" "$backup"
}

@test "setup: installiert nichts neu, wenn claude und codex schon da sind" {
  bash "$SETUP" >/dev/null
  ! grep -q "claude.ai/install.sh" "$CALLS"
  ! grep -q "chatgpt.com/codex/install.sh" "$CALLS"
}

@test "setup: installiert Claude Code und Codex, wenn sie fehlen" {
  remove_stub claude; remove_stub codex
  PATH="$STUBS:/usr/local/bin:/usr/bin:/bin"
  bash "$SETUP" >/dev/null
  grep -q "curl -fsSL https://claude.ai/install.sh" "$CALLS"
  grep -q "curl -fsSL https://chatgpt.com/codex/install.sh" "$CALLS"
}

@test "setup: Git-Einstellungen und commit-msg-Hook sind gesetzt" {
  bash "$SETUP" >/dev/null
  [ "$(git config --global pull.rebase)" = "true" ]
  [ "$(git config --global fetch.prune)" = "true" ]
  [ "$(git config --global core.autocrlf)" = "input" ]
  [ "$(git -C "$SANDBOX/ai-workflow" config core.hooksPath)" = ".githooks" ]
}

@test "setup: legt den Projekt-Ordner ~/projects an" {
  bash "$SETUP" >/dev/null
  [ -d "$HOME/projects" ]
}
