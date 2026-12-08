#!/usr/bin/env bats
# Integrationstests: bin/ai baut ein echtes tmux-Cockpit (eigener tmux-Server,
# claude/codex als Attrappen) und arbeitet mit echten git-Worktrees.

load ../helpers

setup() {
  command -v tmux >/dev/null || skip "tmux nicht installiert"
  sandbox_setup
  new_repo "$SANDBOX/shop"
}

teardown() { sandbox_teardown; }

@test "Cockpit: Standard-Layout mit Orchestrator, Agent View, Shell, Codex-Reviewer, 2 Workern" {
  run "$AI" "$SANDBOX/shop"
  [ "$status" -eq 0 ]
  run pane_titles ai-shop
  [[ "$output" == *"lead:ORCHESTRATOR"* ]]
  [[ "$output" == *"lead:AGENT VIEW"* ]]
  [[ "$output" == *"lead:SHELL"* ]]
  [[ "$output" == *"lead:CODEX REVIEWER"* ]]
  [[ "$output" == *"agents:AGENT 1"* ]]
  [[ "$output" == *"agents:AGENT 2"* ]]
  [[ "$output" != *"CODEX 1"* ]]       # Codex-Worker standardmäßig aus
}

@test "Cockpit: startet die richtigen Programme in den Panes" {
  "$AI" "$SANDBOX/shop"
  wait_for_call "^claude agents --cwd $SANDBOX/shop"
  wait_for_call "^claude --worktree agent-1"
  wait_for_call "^claude --worktree agent-2"
  wait_for_call "^codex$"
}

@test "Cockpit: -n 3 startet drei Claude-Worker" {
  "$AI" "$SANDBOX/shop" -n 3
  [ "$(pane_titles ai-shop | grep -c '^agents:AGENT ')" -eq 3 ]
}

@test "Cockpit: -n 0 erzeugt kein agents-Fenster" {
  "$AI" "$SANDBOX/shop" -n 0
  if tmux list-windows -t ai-shop -F '#W' | grep -qx agents; then return 1; fi
}

@test "Cockpit: -c 1 legt Codex-Worker im eigenen Worktree an" {
  "$AI" "$SANDBOX/shop" -c 1
  pane_titles ai-shop | grep -qx "agents:CODEX 1"
  [ -d "$SANDBOX/shop/.worktrees/codex-1" ]
  local cwd
  cwd="$(tmux list-panes -s -t ai-shop -F '#{pane_title} #{pane_current_path}' | grep '^CODEX 1' | cut -d' ' -f3-)"
  [ "$cwd" = "$SANDBOX/shop/.worktrees/codex-1" ]
}

@test "Cockpit: zweiter Aufruf hängt an statt eine neue Session zu bauen" {
  "$AI" "$SANDBOX/shop"
  run "$AI" "$SANDBOX/shop"
  [[ "$output" == *"läuft schon"* ]]
  [ "$(tmux list-sessions | grep -c '^ai-shop:')" -eq 1 ]
}

@test "Cockpit: aus einem Unterordner wird die Repo-Wurzel verwendet" {
  mkdir -p "$SANDBOX/shop/src/deep"
  "$AI" "$SANDBOX/shop/src/deep"
  tmux has-session -t ai-shop
  run tmux list-panes -s -t ai-shop -F '#{pane_title} #{pane_current_path}'
  [[ "$output" == *"ORCHESTRATOR $SANDBOX/shop"* ]]
}

@test "Cockpit: Worktree-Ordner werden lokal ignoriert" {
  "$AI" "$SANDBOX/shop"
  grep -qxF '.claude/worktrees/' "$SANDBOX/shop/.git/info/exclude"
  grep -qxF '.worktrees/' "$SANDBOX/shop/.git/info/exclude"
}

@test "Cockpit: Fallback-Hinweis, wenn der Worker-Start scheitert (Ordner nicht vertraut)" {
  export CLAUDE_STUB_EXIT=1
  "$AI" "$SANDBOX/shop" -n 1
  local pane i out=""
  pane="$(tmux list-panes -s -t ai-shop -F '#{pane_id} #{pane_title}' | awk '/AGENT 1/{print $1}')"
  for i in $(seq 1 30); do
    out="$(tmux capture-pane -p -t "$pane")"
    [[ "$out" == *"Erst im ORCHESTRATOR dem Ordner vertrauen"* ]] && break
    sleep 0.1
  done
  [[ "$out" == *"Erst im ORCHESTRATOR dem Ordner vertrauen"* ]]
}

@test "Cockpit: nach dem Vertrauen startet der Worker per Enter neu" {
  export CLAUDE_STUB_EXIT=1
  "$AI" "$SANDBOX/shop" -n 1
  local pane i
  pane="$(tmux list-panes -s -t ai-shop -F '#{pane_id} #{pane_title}' | awk '/AGENT 1/{print $1}')"
  wait_for_call "^claude --worktree agent-1"
  [ "$(grep -c '^claude --worktree agent-1' "$CALLS")" -eq 1 ]
  # "Vertrauen" simulieren: Attrappe erfolgreich machen, Enter drücken
  printf '#!/usr/bin/env bash\necho "claude${*:+ $*}" >> "%s"\n' "$CALLS" > "$STUBS/claude"
  tmux send-keys -t "$pane" Enter
  for i in $(seq 1 30); do
    [ "$(grep -c '^claude --worktree agent-1' "$CALLS")" -ge 2 ] && break
    sleep 0.1
  done
  [ "$(grep -c '^claude --worktree agent-1' "$CALLS")" -ge 2 ]
}

@test "Cockpit: ohne codex läuft es weiter, nur ohne Reviewer-Pane" {
  remove_stub codex
  PATH="$STUBS:/usr/bin:/bin"
  run "$AI" "$SANDBOX/shop"
  [ "$status" -eq 0 ]
  [[ "$output" == *"ohne Reviewer-Pane"* ]]
  if pane_titles ai-shop | grep -q "CODEX REVIEWER"; then return 1; fi
}

@test "Cockpit: Ordner ohne git startet ohne Worktrees" {
  mkdir -p "$SANDBOX/notes"
  "$AI" "$SANDBOX/notes" -n 1
  tmux has-session -t ai-notes
  if grep -q -- "--worktree" "$CALLS"; then return 1; fi
}

@test "stop: beendet das Cockpit" {
  "$AI" "$SANDBOX/shop"
  cd "$SANDBOX/shop"
  run "$AI" stop
  [ "$status" -eq 0 ]
  if tmux has-session -t ai-shop 2>/dev/null; then return 1; fi
}

@test "Ende-zu-Ende: Agent arbeitet im Branch, review --all prüft ihn, clean räumt auf" {
  cd "$SANDBOX/shop"
  add_branch_commit "$SANDBOX/shop" worktree-agent-1
  run "$AI" review --all
  [ "$status" -eq 0 ]
  [ -f .git/ai-reviews/worktree-agent-1.md ]
  run "$AI" clean
  [ "$status" -eq 0 ]
}

@test "Regression: aus Unterordner gestartet, findet 'ai stop' die Session trotzdem" {
  mkdir -p "$SANDBOX/shop/src"
  "$AI" "$SANDBOX/shop/src"
  cd "$SANDBOX/shop/src"
  run "$AI" stop
  [[ "$output" == *"beendet"* ]]
  if tmux has-session -t ai-shop 2>/dev/null; then return 1; fi
}

@test "Regression: alle Worker teilen sich genau EIN agents-Fenster" {
  # 07.12.2026: pro Worker entstand ein eigenes Fenster (2:agents, 3:agents),
  # weil eine Variable in einer Subshell gesetzt wurde.
  "$AI" "$SANDBOX/shop" -n 3 -c 1
  [ "$(tmux list-windows -t ai-shop -F '#W' | grep -cx agents)" -eq 1 ]
  [ "$(tmux list-windows -t ai-shop | wc -l)" -eq 2 ]
  [ "$(tmux list-panes -t ai-shop:agents | wc -l)" -eq 4 ]
}

@test "Cockpit: lead-Fenster hat genau 4 Panes (Orchestrator, Agent View, Shell, Codex)" {
  "$AI" "$SANDBOX/shop"
  [ "$(tmux list-panes -t ai-shop:lead | wc -l)" -eq 4 ]
}

# --- ai office (Pixel-Büro) ---------------------------------------------

office_stub() {
  # npx-Attrappe, die wie der echte Server weiterläuft, bis tmux sie beendet
  printf '#!/usr/bin/env bash\necho "npx $*" >> "$CALLS"\nsleep 30\n' > "$STUBS/npx"
  chmod +x "$STUBS/npx"
}

@test "office: startet Pixel Agents im eigenen Fenster des Cockpits, nur zum Zuschauen" {
  office_stub
  "$AI" "$SANDBOX/shop"
  run "$AI" office "$SANDBOX/shop"
  [ "$status" -eq 0 ]
  tmux list-windows -t ai-shop -F '#W' | grep -qx office
  wait_for_call "npx -y pixel-agents@"
  grep -q -- "--no-terminal" "$CALLS"
  grep -q -- "--port 3100" "$CALLS"
}

@test "office: zweiter Aufruf öffnet kein zweites Büro" {
  office_stub
  "$AI" "$SANDBOX/shop"
  "$AI" office "$SANDBOX/shop"
  run "$AI" office "$SANDBOX/shop"
  [ "$status" -eq 0 ]
  [[ "$output" == *"läuft schon"* ]]
  [ "$(tmux list-windows -t ai-shop -F '#W' | grep -cx office)" -eq 1 ]
}

@test "office: ohne Cockpit läuft das Büro im aktuellen Terminal" {
  office_stub
  run "$AI" office "$SANDBOX/shop"
  [ "$status" -eq 0 ]
  [[ "$output" == *"pixel-agents@"*"--no-terminal"* ]]
}

@test "office: bricht ab, wenn Node.js in Ubuntu fehlt" {
  # PATH ohne npx: nur Stubs und die Systemprogramme, die bin/ai braucht
  local bin="$SANDBOX/bin"; mkdir -p "$bin"
  for t in bash git tmux dirname readlink basename sed grep cat; do ln -sf "$(command -v $t)" "$bin/$t"; done
  run env PATH="$bin" "$AI" office "$SANDBOX/shop"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Node.js fehlt"* ]]
}
