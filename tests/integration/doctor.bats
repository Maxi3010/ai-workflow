#!/usr/bin/env bats
# Integrationstests: ai doctor nach einem Setup-Lauf in der Sandbox,
# und ai playground als Übungsprojekt.

load ../helpers

setup() {
  sandbox_setup
  cp -r "$REPO_ROOT" "$SANDBOX/ai-workflow"
  rm -rf "$SANDBOX/ai-workflow/.git"
  git -C "$SANDBOX/ai-workflow" init -q
  local repo
  for repo in blader/humanizer hardikpandya/stop-slop; do
    mkdir -p "$SANDBOX/skillsrc/$repo"
    printf -- '---\nname: x\ndescription: x\n---\n' > "$SANDBOX/skillsrc/$repo/SKILL.md"
    git -C "$SANDBOX/skillsrc/$repo" init -q
    git -C "$SANDBOX/skillsrc/$repo" add SKILL.md
    git -C "$SANDBOX/skillsrc/$repo" commit -q -m init
  done
  export AI_SKILL_BASE_URL="file://$SANDBOX/skillsrc"
  bash "$SANDBOX/ai-workflow/setup/02-wsl.sh" >/dev/null 2>&1
  export PATH="$HOME/.local/bin:$PATH"
}

teardown() { sandbox_teardown; }

@test "doctor: nach dem Setup ist alles grün" {
  run ai doctor
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [[ "$output" == *"Alles eingerichtet"* ]]
}

@test "doctor: erkennt einen kaputten Link und nennt die Lösung" {
  rm "$HOME/.claude/CLAUDE.md"
  run ai doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"CLAUDE.md zeigt nicht ins Repo"* ]]
  [[ "$output" == *"02-wsl.sh erneut ausführen"* ]]
}

@test "doctor: erkennt fehlendes Programm" {
  rm "$STUBS/codex"
  PATH="$HOME/.local/bin:$STUBS:/usr/local/bin:/usr/bin:/bin"
  run ai doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"codex fehlt"* ]]
}

@test "doctor: erkennt fehlenden GitHub-Login" {
  export GH_STUB_EXIT=1
  run ai doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"gh auth login"* ]]
}

@test "doctor: erkennt fehlenden Schreib-Skill" {
  rm "$HOME/.codex/skills/humanizer"
  run ai doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"humanizer fehlt für codex"* ]]
}

@test "doctor: erkennt veralteten Stand von ai-workflow (Regel: neuester Stand)" {
  local R="$SANDBOX/ai-workflow"
  git -C "$R" add -A && git -C "$R" commit -q -m base
  git clone -q --bare "$R" "$SANDBOX/origin.git"
  git -C "$R" remote add origin "$SANDBOX/origin.git"
  git -C "$R" fetch -q origin && git -C "$R" branch -q -u origin/main
  # jemand anderes pusht einen neuen Commit
  git clone -q "$SANDBOX/origin.git" "$SANDBOX/other"
  git -C "$SANDBOX/other" commit -q --allow-empty -m newer
  git -C "$SANDBOX/other" push -q origin main
  run ai doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"1 Commit(s) hinter GitHub"* ]]
}

@test "playground: Übungsprojekt mit 2 offenen Aufgaben und versteckten Fehlern" {
  command -v python3 >/dev/null || skip "python3 fehlt"
  run ai playground "$SANDBOX/pg"
  [ "$status" -eq 0 ]
  cd "$SANDBOX/pg"
  [ "$(git log --oneline | wc -l)" -eq 1 ]
  run python3 -m unittest
  [[ "$output" == *"errors=6"* ]]        # zwei Aufgaben, je 3 Tests
  # Der Fehler, den Codex finden soll: leere Liste
  run python3 -c "from textstats.stats import average_word_length; average_word_length([])"
  [ "$status" -ne 0 ]
}

@test "playground: überschreibt kein bestehendes Projekt" {
  mkdir -p "$SANDBOX/pg"
  run ai playground "$SANDBOX/pg"
  [ "$status" -ne 0 ]
  [[ "$output" == *"existiert schon"* ]]
}

@test "doctor: meldet Programme aus Windows statt Linux" {
  [ -w /mnt ] || skip "/mnt nicht beschreibbar"
  rm "$STUBS/codex"
  mkdir -p "$SANDBOX/winbin"
  printf '#!/bin/sh\nexit 0\n' > "$SANDBOX/winbin/codex"; chmod +x "$SANDBOX/winbin/codex"
  ln -sfn "$SANDBOX/winbin" /mnt/ai-test-doc
  PATH="$HOME/.local/bin:$STUBS:/usr/bin:/bin:/mnt/ai-test-doc"
  run ai doctor
  rm -f /mnt/ai-test-doc
  [ "$status" -eq 1 ]
  [[ "$output" == *"codex kommt aus Windows"* ]]
}

@test "doctor: erkennt fehlenden Claude-Login" {
  export CLAUDE_STUB_EXIT=1
  run ai doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"Claude nicht angemeldet"* ]]
}

@test "doctor: erkennt fehlenden Codex-Login" {
  export CODEX_STUB_EXIT=1
  run ai doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"Codex nicht angemeldet"* ]]
}

@test "doctor: prüft die Logins mit den offiziellen Befehlen" {
  ai doctor >/dev/null || true
  grep -qx "claude auth status" "$CALLS"
  grep -qx "codex login status" "$CALLS"
}

@test "doctor: fehlendes bubblewrap ist nur eine Warnung" {
  # Auf manchen Maschinen (z. B. GitHub-Runner) ist bwrap systemweit installiert
  if PATH="/usr/bin:/bin" command -v bwrap >/dev/null; then skip "bwrap ist im System installiert"; fi
  rm "$STUBS/bwrap"
  PATH="$HOME/.local/bin:$STUBS:/usr/bin:/bin"
  run ai doctor
  [[ "$output" == *"bubblewrap fehlt"* ]]
  [[ "$output" == *"Alles eingerichtet"* ]]
}

@test "Regression: doctor erkennt, wenn Claude Code Regeln aus settings.json entfernt hat" {
  jq 'del(.worktree) | .permissions.ask -= ["Bash(rm *)"]' "$HOME/.claude/settings.json" > "$BATS_TEST_TMPDIR/s.json"
  cp "$BATS_TEST_TMPDIR/s.json" "$HOME/.claude/settings.json"
  run ai doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"weicht vom Repo ab"* ]]
  [[ "$output" == *"claude-settings.sh apply"* ]]
}
