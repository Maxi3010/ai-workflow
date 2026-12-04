#!/usr/bin/env bats
# Unit-Tests: einzelne Funktionen aus bin/ai, ohne tmux.

load ../helpers

setup() {
  sandbox_setup
  # Funktionen laden, ohne main auszuführen
  # shellcheck disable=SC1090
  source "$AI"
  set +e +u   # bats braucht die Kontrolle über Fehler selbst
}

teardown() { sandbox_teardown; }

# --- session_name ------------------------------------------------------

@test "session_name: einfacher Ordnername bekommt Präfix ai-" {
  run session_name "/home/max/projekte/shop"
  [ "$output" = "ai-shop" ]
}

@test "session_name: Leerzeichen und Punkte werden tmux-tauglich ersetzt" {
  run session_name "/home/max/My Proj.v2"
  [ "$output" = "ai-My-Proj-v2" ]
}

# --- Argumentprüfung von cmd_start -------------------------------------

@test "cmd_start: -n muss eine Zahl sein" {
  run cmd_start -n abc
  [ "$status" -ne 0 ]
  [[ "$output" == *"-n erwartet eine Zahl"* ]]
}

@test "cmd_start: -c muss eine Zahl sein" {
  run cmd_start -c x
  [ "$status" -ne 0 ]
  [[ "$output" == *"-c erwartet eine Zahl"* ]]
}

@test "cmd_start: mehr als 10 Agenten insgesamt werden abgelehnt" {
  run cmd_start -n 8 -c 3
  [ "$status" -ne 0 ]
  [[ "$output" == *"Mehr als 10 Agenten"* ]]
}

@test "cmd_start: nicht existierendes Verzeichnis wird abgelehnt" {
  run cmd_start "$SANDBOX/gibts-nicht"
  [ "$status" -ne 0 ]
  [[ "$output" == *"gibt es nicht"* ]]
}

@test "Standardwerte: 2 Claude-Worker, 0 Codex-Worker (Codex ist Reviewer)" {
  [ "$DEFAULT_AGENTS" = "2" ]
  [ "$DEFAULT_CODEX" = "0" ]
}

# --- ensure_worktree_ignored -------------------------------------------

@test "ensure_worktree_ignored: trägt beide Worktree-Ordner genau einmal ein" {
  new_repo "$SANDBOX/repo"
  ensure_worktree_ignored "$SANDBOX/repo"
  ensure_worktree_ignored "$SANDBOX/repo"   # zweimal: idempotent
  local ex="$SANDBOX/repo/.git/info/exclude"
  [ "$(grep -cxF '.claude/worktrees/' "$ex")" -eq 1 ]
  [ "$(grep -cxF '.worktrees/' "$ex")" -eq 1 ]
}

@test "ensure_worktree_ignored: verändert die .gitignore des Projekts nicht" {
  new_repo "$SANDBOX/repo"
  ensure_worktree_ignored "$SANDBOX/repo"
  [ ! -e "$SANDBOX/repo/.gitignore" ]
}

# --- codex_worktree ----------------------------------------------------

@test "codex_worktree: legt Worktree und Branch an" {
  new_repo "$SANDBOX/repo"
  run codex_worktree "$SANDBOX/repo" codex-1
  [ "$status" -eq 0 ]
  [ "$output" = "$SANDBOX/repo/.worktrees/codex-1" ]
  [ -d "$SANDBOX/repo/.worktrees/codex-1" ]
  git -C "$SANDBOX/repo" show-ref --verify --quiet refs/heads/codex-1
}

@test "codex_worktree: zweiter Aufruf verwendet bestehenden Worktree wieder" {
  new_repo "$SANDBOX/repo"
  codex_worktree "$SANDBOX/repo" codex-1 >/dev/null
  run codex_worktree "$SANDBOX/repo" codex-1
  [ "$status" -eq 0 ]
  [ "$(git -C "$SANDBOX/repo" worktree list | grep -c codex-1)" -eq 1 ]
}

# --- default_base ------------------------------------------------------

@test "default_base: erkennt main" {
  new_repo "$SANDBOX/repo" main
  cd "$SANDBOX/repo"
  run default_base
  [ "$output" = "main" ]
}

@test "default_base: fällt auf master zurück, wenn es kein main gibt" {
  new_repo "$SANDBOX/repo" master
  cd "$SANDBOX/repo"
  run default_base
  [ "$output" = "master" ]
}

# --- review_one / cmd_review -------------------------------------------

@test "review: ruft codex exec mit Nur-Lese-Auftrag auf und legt Bericht ab" {
  new_repo "$SANDBOX/repo"
  add_branch_commit "$SANDBOX/repo" worktree-agent-1
  cd "$SANDBOX/repo"
  run cmd_review worktree-agent-1
  [ "$status" -eq 0 ]
  grep -q "^codex exec .*Do NOT modify any files" "$CALLS"
  grep -q "worktree-agent-1" "$CALLS"
  [ -f "$SANDBOX/repo/.git/ai-reviews/worktree-agent-1.md" ]
}

@test "review: verlangt ein eindeutiges Urteil MERGEN/NACHARBEIT" {
  new_repo "$SANDBOX/repo"
  add_branch_commit "$SANDBOX/repo" worktree-agent-1
  cd "$SANDBOX/repo"
  run cmd_review worktree-agent-1
  grep -q "Urteil: MERGEN' or 'Urteil: NACHARBEIT" "$CALLS"
}

@test "review: Branch ohne neue Commits wird übersprungen" {
  new_repo "$SANDBOX/repo"
  git -C "$SANDBOX/repo" branch codex-1
  cd "$SANDBOX/repo"
  run cmd_review codex-1
  [ "$status" -eq 0 ]
  [[ "$output" == *"übersprungen"* ]]
  if grep -q "^codex" "$CALLS"; then return 1; fi
}

@test "review: unbekannter Branch bricht mit Fehler ab" {
  new_repo "$SANDBOX/repo"
  cd "$SANDBOX/repo"
  run cmd_review gibts-nicht
  [ "$status" -ne 0 ]
  [[ "$output" == *"gibt es nicht"* ]]
}

@test "review --all: prüft alle Agenten-Branches, ignoriert andere" {
  new_repo "$SANDBOX/repo"
  add_branch_commit "$SANDBOX/repo" worktree-agent-1
  add_branch_commit "$SANDBOX/repo" codex-1
  add_branch_commit "$SANDBOX/repo" feature-privat
  cd "$SANDBOX/repo"
  run cmd_review --all
  [ "$status" -eq 0 ]
  [ "$(grep -c '^codex exec' "$CALLS")" -eq 2 ]
  if grep -q "feature-privat" "$CALLS"; then return 1; fi
}

@test "review: ohne codex gibt es eine klare Fehlermeldung" {
  remove_stub codex
  PATH="$STUBS:/usr/bin:/bin"
  new_repo "$SANDBOX/repo"
  cd "$SANDBOX/repo"
  run cmd_review
  [ "$status" -ne 0 ]
  [[ "$output" == *"'codex' fehlt"* ]]
}

# --- cmd_task / cmd_init -----------------------------------------------

@test "task: ohne Auftrag kommt eine Fehlermeldung" {
  run cmd_task
  [ "$status" -ne 0 ]
  [[ "$output" == *"Auftrag fehlt"* ]]
}

@test "task: startet einen Claude-Hintergrund-Agenten" {
  run cmd_task "fix the login test"
  [ "$status" -eq 0 ]
  grep -qx "claude --bg fix the login test" "$CALLS"
}

@test "init: legt .worktreeinclude an und überschreibt sie danach nicht" {
  new_repo "$SANDBOX/repo"
  cd "$SANDBOX/repo"
  run cmd_init
  [ "$status" -eq 0 ]
  grep -qx ".env" .worktreeinclude
  echo "eigene-zeile" > .worktreeinclude
  run cmd_init
  [[ "$output" == *"existiert schon"* ]]
  grep -qx "eigene-zeile" .worktreeinclude
}

@test "init: außerhalb eines git-Repos kommt eine Fehlermeldung" {
  mkdir -p "$SANDBOX/plain" && cd "$SANDBOX/plain"
  run cmd_init
  [ "$status" -ne 0 ]
  [[ "$output" == *"Kein git-Repo"* ]]
}

# --- usage -------------------------------------------------------------

@test "help: listet jeden Unterbefehl" {
  run usage
  local cmd
  for cmd in "ai task" "ai review" "ai list" "ai stop" "ai clean" "ai init" "ai help"; do
    [[ "$output" == *"$cmd"* ]] || { echo "fehlt in der Hilfe: $cmd"; return 1; }
  done
}

# --- cmd_cloud / cmd_awake ---------------------------------------------

cloud_repo() {
  # Repo mit Remote, damit @{upstream} existiert
  new_repo "$SANDBOX/repo"
  git clone -q --bare "$SANDBOX/repo" "$SANDBOX/origin.git"
  git -C "$SANDBOX/repo" remote add origin "$SANDBOX/origin.git"
  git -C "$SANDBOX/repo" fetch -q origin
  git -C "$SANDBOX/repo" branch -q -u origin/main
  cd "$SANDBOX/repo"
}

@test "cloud: ohne Auftrag kommt eine Fehlermeldung" {
  run cmd_cloud
  [ "$status" -ne 0 ]
  [[ "$output" == *"Auftrag fehlt"* ]]
}

@test "cloud: startet eine Claude-Cloud-Session mit Branch-, PR- und Attributionsregeln" {
  cloud_repo
  run cmd_cloud "fix the login test"
  [ "$status" -eq 0 ]
  grep -q "^claude --cloud fix the login test" "$CALLS"
  grep -q "draft pull request" "$CALLS"
  grep -q "No AI attribution" "$CALLS"
  [[ "$output" == *"claude --teleport"* ]]
}

@test "cloud: warnt vor nicht gepushten Commits" {
  cloud_repo
  git commit -q --allow-empty -m "lokal"
  run cmd_cloud "x"
  [[ "$output" == *"1 Commit(s) noch nicht gepusht"* ]]
}

@test "cloud: warnt vor uncommitteten Änderungen" {
  cloud_repo
  echo x > neu.txt
  run cmd_cloud "x"
  [[ "$output" == *"uncommittete Änderungen"* ]]
}

@test "cloud: warnt, wenn der Branch nicht auf GitHub liegt" {
  new_repo "$SANDBOX/repo"; cd "$SANDBOX/repo"
  run cmd_cloud "x"
  [[ "$output" == *"kein Gegenstück auf GitHub"* ]]
}

@test "cloud --codex: braucht AI_CODEX_ENV" {
  cloud_repo
  unset AI_CODEX_ENV
  run cmd_cloud --codex "x"
  [ "$status" -ne 0 ]
  [[ "$output" == *"AI_CODEX_ENV fehlt"* ]]
}

@test "cloud --codex: ruft codex cloud exec mit der Umgebung auf" {
  cloud_repo
  export AI_CODEX_ENV=env_123
  run cmd_cloud --codex "fix it"
  [ "$status" -eq 0 ]
  grep -q "^codex cloud exec --env env_123 fix it" "$CALLS"
  [[ "$output" == *"codex apply"* ]]
}

@test "awake: außerhalb von WSL kommt eine klare Meldung" {
  PATH="$STUBS:/usr/bin:/bin"
  run cmd_awake
  [ "$status" -ne 0 ]
  [[ "$output" == *"nur in WSL"* ]]
}

@test "awake: ruft PowerShell mit SetThreadExecutionState auf" {
  make_stub powershell.exe
  run cmd_awake
  grep -q "SetThreadExecutionState" "$CALLS"
}
