#!/usr/bin/env bats
# Unit-Tests: Zusammenführen von config/settings.json nach ~/.claude/settings.json.
# Hintergrund (05.12.2026): ~/.claude/settings.json war ein Link ins Repo. Claude Code
# hat die Datei beim ersten Start neu geschrieben, zwei Einträge fehlten danach, und
# git pull blieb wegen der Änderung im Repo hängen.

load ../helpers

SCRIPT="$REPO_ROOT/scripts/claude-settings.sh"

setup() {
  export AI_SETTINGS_DST="$BATS_TEST_TMPDIR/home/.claude/settings.json"
  mkdir -p "$(dirname "$AI_SETTINGS_DST")"
}

@test "apply: legt die Datei an, check ist danach grün" {
  run "$SCRIPT" apply
  [ "$status" -eq 0 ]
  "$SCRIPT" check
}

@test "Ergebnis ist eine Kopie, kein Link" {
  "$SCRIPT" apply
  [ -f "$AI_SETTINGS_DST" ] && [ ! -L "$AI_SETTINGS_DST" ]
}

@test "Regression: von Claude Code umgeschriebene Datei – check findet die fehlenden Einträge" {
  jq 'del(.teammateMode, .worktree) | .permissions.ask -= ["Bash(rm *)"]' \
    "$REPO_ROOT/config/settings.json" > "$AI_SETTINGS_DST"
  run "$SCRIPT" check
  [ "$status" -eq 1 ]
  [[ "$output" == *"ask: Bash(rm *)"* ]]
  [[ "$output" == *"teammateMode"* ]]
  [[ "$output" == *"worktree.baseRef"* ]]
}

@test "apply: eigene Einträge von Claude Code bleiben (theme, model, eigene allow-Regeln)" {
  printf '{"theme":"dark","model":"opus","permissions":{"allow":["Bash(make *)"]}}' > "$AI_SETTINGS_DST"
  "$SCRIPT" apply
  [ "$(jq -r .theme "$AI_SETTINGS_DST")" = dark ]
  [ "$(jq -r .model "$AI_SETTINGS_DST")" = opus ]
  jq -e '.permissions.allow | index("Bash(make *)")' "$AI_SETTINGS_DST" >/dev/null
  "$SCRIPT" check
}

@test "apply: Regeln aus dem Repo gewinnen bei Widerspruch (Attribution bleibt aus)" {
  printf '{"attribution":{"commit":"Co-Authored-By: Claude","pr":"x"}}' > "$AI_SETTINGS_DST"
  "$SCRIPT" apply
  [ "$(jq -r .attribution.commit "$AI_SETTINGS_DST")" = "" ]
  [ "$(jq -r .attribution.pr "$AI_SETTINGS_DST")" = "" ]
}

@test "apply: entfernt keine Listeneinträge (nur Vereinigung)" {
  printf '{"permissions":{"deny":["Read(~/geheim/**)"]}}' > "$AI_SETTINGS_DST"
  "$SCRIPT" apply
  jq -e '.permissions.deny | index("Read(~/geheim/**)")' "$AI_SETTINGS_DST" >/dev/null
  jq -e '.permissions.deny | index("Read(~/.ssh/**)")' "$AI_SETTINGS_DST" >/dev/null
}

@test "apply: Backup vor jeder Änderung, keins wenn nichts zu tun ist" {
  printf '{"theme":"dark"}' > "$AI_SETTINGS_DST"
  "$SCRIPT" apply
  [ "$(find "$(dirname "$AI_SETTINGS_DST")" -name 'settings.json.bak-*' | wc -l)" -eq 1 ]
  grep -q '"theme":"dark"' "$(find "$(dirname "$AI_SETTINGS_DST")" -name 'settings.json.bak-*')"
  run "$SCRIPT" apply
  [[ "$output" == *"schon aktuell"* ]]
  [ "$(find "$(dirname "$AI_SETTINGS_DST")" -name 'settings.json.bak-*' | wc -l)" -eq 1 ]
}

@test "Regression: alter Link ins Repo wird durch Kopie ersetzt, Repo-Datei bleibt unverändert" {
  local before
  before="$(sha256sum "$REPO_ROOT/config/settings.json")"
  ln -s "$REPO_ROOT/config/settings.json" "$AI_SETTINGS_DST"
  run "$SCRIPT" apply
  [ "$status" -eq 0 ]
  [ ! -L "$AI_SETTINGS_DST" ]
  [ -L "$(find "$(dirname "$AI_SETTINGS_DST")" -name 'settings.json.bak-*')" ]
  [ "$(sha256sum "$REPO_ROOT/config/settings.json")" = "$before" ]
  # Schreibt Claude Code jetzt in die Datei, bleibt das Repo sauber
  echo '{}' > "$AI_SETTINGS_DST"
  [ "$(sha256sum "$REPO_ROOT/config/settings.json")" = "$before" ]
}

@test "apply: kaputtes JSON wird gesichert und ersetzt" {
  echo '{ kaputt' > "$AI_SETTINGS_DST"
  "$SCRIPT" apply
  "$SCRIPT" check
  grep -q 'kaputt' "$(find "$(dirname "$AI_SETTINGS_DST")" -name 'settings.json.bak-*')"
}
