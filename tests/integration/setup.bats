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

  # Lokale Attrappen der Skill-Repos statt GitHub
  local repo
  for repo in blader/humanizer hardikpandya/stop-slop; do
    mkdir -p "$SANDBOX/skillsrc/$repo"
    printf -- '---\nname: %s\ndescription: test\n---\n' "${repo#*/}" > "$SANDBOX/skillsrc/$repo/SKILL.md"
    git -C "$SANDBOX/skillsrc/$repo" init -q
    git -C "$SANDBOX/skillsrc/$repo" add SKILL.md
    git -C "$SANDBOX/skillsrc/$repo" commit -q -m init
  done
  export AI_SKILL_BASE_URL="file://$SANDBOX/skillsrc"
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
  # settings.json ist eine Kopie, kein Link (Claude Code schreibt selbst hinein)
  [ -f "$HOME/.claude/settings.json" ] && [ ! -L "$HOME/.claude/settings.json" ]
  bash "$R/scripts/claude-settings.sh" check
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
  if grep -q "claude.ai/install.sh" "$CALLS"; then return 1; fi
  if grep -q "chatgpt.com/codex/install.sh" "$CALLS"; then return 1; fi
}

@test "setup: installiert Claude Code und Codex, wenn sie fehlen" {
  remove_stub claude; remove_stub codex
  PATH="$STUBS:/usr/bin:/bin"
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

@test "setup: Schreib-Skills humanizer und stop-slop für Claude und Codex" {
  bash "$SETUP" >/dev/null
  local s
  for s in humanizer stop-slop; do
    [ -f "$HOME/.claude/skills/$s/SKILL.md" ] || { echo "Claude: $s fehlt"; return 1; }
    [ -f "$HOME/.codex/skills/$s/SKILL.md" ]  || { echo "Codex: $s fehlt"; return 1; }
    [ "$(readlink -f "$HOME/.claude/skills/$s")" = "$(readlink -f "$HOME/.codex/skills/$s")" ]
  done
}

@test "setup: zweiter Lauf holt den neuesten Stand der Skills (git pull)" {
  bash "$SETUP" >/dev/null
  echo "neue Regel" >> "$SANDBOX/skillsrc/blader/humanizer/SKILL.md"
  git -C "$SANDBOX/skillsrc/blader/humanizer" commit -qam "update"
  run bash "$SETUP"
  [[ "$output" == *"humanizer aktualisiert"* ]]
  grep -q "neue Regel" "$HOME/.claude/skills/humanizer/SKILL.md"
}

@test "setup: läuft weiter, wenn ein Skill nicht geklont werden kann" {
  export AI_SKILL_BASE_URL="file://$SANDBOX/gibts-nicht"
  run bash "$SETUP"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Klonen fehlgeschlagen"* ]]
}

@test "Regression: fehlgeschlagene Installation wird nicht als OK gemeldet" {
  remove_stub codex
  export NPM_STUB_EXIT=1
  PATH="$STUBS:/usr/bin:/bin"
  export CURL_STUB_EXIT=22
  run bash "$SETUP"
  [ "$status" -eq 0 ]
  [[ "$output" != *"Codex installiert"* ]]
  [[ "$output" == *"Codex konnte nicht installiert werden"* ]]
  [[ "$output" == *"Fertig, aber mit Problemen"* ]]
}

@test "setup: Codex über npm, wenn der Installer nicht erreichbar ist" {
  remove_stub codex
  PATH="$STUBS:/usr/bin:/bin"
  export CURL_STUB_EXIT=22
  # npm-Attrappe, die codex "installiert"
  printf '#!/usr/bin/env bash\necho "npm $*" >> "%s"\nprintf "#!/bin/sh\\nexit 0\\n" > "%s/codex"; chmod +x "%s/codex"\n' "$CALLS" "$STUBS" "$STUBS" > "$STUBS/npm"
  chmod +x "$STUBS/npm"
  make_stub node   # Linux-node vorhanden
  run bash "$SETUP"
  grep -q "npm install -g @openai/codex" "$CALLS"
  [[ "$output" == *"versuche npm"* ]]
  [[ "$output" == *"Codex installiert"* ]]
}

# --- Situation auf Maximilians Rechner (04.12.2026): zsh, npm aus Windows --

@test "Regression: zsh als Shell – PATH landet in .zshrc und .bashrc" {
  export SHELL=/usr/bin/zsh
  run bash "$SETUP"
  [ "$status" -eq 0 ]
  grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "$HOME/.zshrc"
  grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "$HOME/.bashrc"
  [[ "$output" == *"exec zsh"* ]]
}

@test "Regression: PATH wird geschrieben, auch wenn ~/.local/bin schon im PATH steht" {
  export PATH="$HOME/.local/bin:$PATH"
  bash "$SETUP" >/dev/null
  grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "$HOME/.bashrc"
}

@test "setup: bestehende .zshrc wird ergänzt, nicht überschrieben, und nur einmal" {
  echo 'eval "$(starship init zsh)"' > "$HOME/.zshrc"
  bash "$SETUP" >/dev/null
  bash "$SETUP" >/dev/null
  grep -qF 'starship init zsh' "$HOME/.zshrc"
  [ "$(grep -cxF 'export PATH="$HOME/.local/bin:$PATH"' "$HOME/.zshrc")" -eq 1 ]
}

@test "Regression: bash-Nutzer bekommen keine .zshrc angelegt" {
  export SHELL=/bin/bash
  bash "$SETUP" >/dev/null
  [ ! -e "$HOME/.zshrc" ]
}

@test "Regression: npm aus Windows (/mnt/c) wird nie benutzt" {
  remove_stub codex; remove_stub npm
  export CURL_STUB_EXIT=22
  # Windows-npm nachstellen: liegt unter /mnt/..., kein Linux-node vorhanden
  local winbin="$SANDBOX/mnt/c/Program Files/nodejs"
  mkdir -p "$winbin"
  printf '#!/usr/bin/env bash\necho "WINDOWS-npm $*" >> "%s"\n' "$CALLS" > "$winbin/npm"
  chmod +x "$winbin/npm"
  # have() erkennt Windows-Pfade an /mnt/ – Sandbox-Pfad deshalb über einen Link unter /mnt
  [ -w /mnt ] || skip "/mnt nicht beschreibbar"
  ln -sfn "$SANDBOX/mnt/c" /mnt/ai-test-c
  PATH="$STUBS:/usr/bin:/bin:/mnt/ai-test-c/Program Files/nodejs"
  run bash "$SETUP"
  rm -f /mnt/ai-test-c
  if grep -q "WINDOWS-npm" "$CALLS"; then echo "Windows-npm wurde aufgerufen"; return 1; fi
  [[ "$output" == *"npm aus Windows"* ]]
  [[ "$output" == *"Codex konnte nicht installiert werden"* ]]
}

@test "Regression: claude/codex aus Windows zählen nicht als installiert" {
  remove_stub claude
  [ -w /mnt ] || skip "/mnt nicht beschreibbar"
  mkdir -p "$SANDBOX/winbin"
  printf '#!/bin/sh\necho "WINDOWS-claude $*" >> "%s"\n' "$CALLS" > "$SANDBOX/winbin/claude"
  chmod +x "$SANDBOX/winbin/claude"
  ln -sfn "$SANDBOX/winbin" /mnt/ai-test-win
  PATH="$STUBS:/usr/bin:/bin:/mnt/ai-test-win"
  run bash "$SETUP"
  rm -f /mnt/ai-test-win
  grep -q "curl -fsSL https://claude.ai/install.sh" "$CALLS"
  [[ "$output" != *"Claude Code ist bereits installiert"* ]]
}

# --- Funde vom ersten echten Lauf (04.12.2026, Teil 2) -------------------

@test "Regression: Codex-Installer fragt nicht 'Start Codex now?' (CODEX_NON_INTERACTIVE)" {
  grep -q 'CODEX_NON_INTERACTIVE=1 sh' "$SETUP"
}

@test "setup: installiert bubblewrap für die Codex-Sandbox" {
  bash "$SETUP" >/dev/null
  grep -q "apt-get install .*bubblewrap" "$CALLS"
}

@test "setup: unter WSL BROWSER=wslview, damit Login-Links nicht abgeschnitten werden" {
  make_stub wslview
  bash "$SETUP" >/dev/null
  grep -qxF 'export BROWSER=wslview' "$HOME/.bashrc"
}

@test "setup: ohne wslview wird kein BROWSER gesetzt" {
  bash "$SETUP" >/dev/null
  if grep -q 'BROWSER=' "$HOME/.bashrc"; then return 1; fi
}
