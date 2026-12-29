#!/usr/bin/env bats
# Einzelprüfungen: alles, was ich sonst immer wieder sagen müsste,
# als automatische Regel. Schlägt eine fehl, ist eine Vereinbarung gebrochen.

load ../helpers

# --- Wasserzeichen ------------------------------------------------------

@test "Regel: keine KI-Wasserzeichen in der gesamten Git-Historie" {
  git -C "$REPO_ROOT" rev-parse HEAD >/dev/null 2>&1 || skip "kein git-Repo"
  cd "$REPO_ROOT"
  run "$REPO_ROOT/scripts/check-no-ai-attribution.sh" --history
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
}

@test "Regel: Claude-Settings schalten Commit- und PR-Attribution ab" {
  run jq -r '.attribution.commit, .attribution.pr, .attribution.sessionUrl' "$REPO_ROOT/config/settings.json"
  [ "$output" = $'\n\nfalse' ]
}

@test "Regel: CLAUDE.md verbietet Wasserzeichen ausdrücklich" {
  grep -q "Keine KI-Wasserzeichen" "$REPO_ROOT/config/CLAUDE.md"
}

@test "Regel: commit-msg- und pre-commit-Hook existieren und sind ausführbar" {
  [ -x "$REPO_ROOT/.githooks/pre-commit" ]
  [ -x "$REPO_ROOT/.githooks/commit-msg" ]
  [ -x "$REPO_ROOT/scripts/check-no-ai-attribution.sh" ]
}

# --- Immer neuester Stand -----------------------------------------------

@test "Regel: CLAUDE.md verlangt, vor der Arbeit den neuesten Stand zu holen" {
  grep -q "Immer auf dem neuesten Stand arbeiten" "$REPO_ROOT/config/CLAUDE.md"
  grep -q "git pull --rebase" "$REPO_ROOT/config/CLAUDE.md"
}

@test "Regel: Setup stellt pull.rebase und fetch.prune ein" {
  grep -q "pull.rebase true" "$REPO_ROOT/setup/02-wsl.sh"
  grep -q "fetch.prune true" "$REPO_ROOT/setup/02-wsl.sh"
}

# --- Codex als Reviewer -------------------------------------------------

@test "Regel: Claude lässt Arbeit vor dem Fertigmelden von Codex prüfen" {
  grep -q "ai review" "$REPO_ROOT/config/CLAUDE.md"
  grep -q "Urteil" "$REPO_ROOT/config/CLAUDE.md"
}

@test "Regel: 'ai review' ist ohne Rückfrage erlaubt" {
  run jq -r '.permissions.allow[]' "$REPO_ROOT/config/settings.json"
  [[ "$output" == *"Bash(ai review)"* ]]
  [[ "$output" == *"Bash(ai review *)"* ]]
}

# --- Sicherheit ---------------------------------------------------------

@test "Regel: Force-Push und .env-Lesen sind verboten" {
  run jq -r '.permissions.deny[]' "$REPO_ROOT/config/settings.json"
  [[ "$output" == *"Bash(git push --force *)"* ]]
  grep -qxF 'Read(.env)' <<<"$output"
  grep -qxF 'Read(.env.*)' <<<"$output"
  grep -qxF 'Read(!.env.example)' <<<"$output"
  local ask
  ask="$(jq -r '.permissions.ask[]' "$REPO_ROOT/config/settings.json")"
  for rule in 'Bash(git push *)' 'Bash(git * push *)' 'Bash(git * push)'; do
    grep -qxF "$rule" <<<"$ask" || { echo "missing push approval: $rule"; return 1; }
  done
}

# --- Englische Namen ----------------------------------------------------

@test "Regel: Projektordner heißt projects (englisch), nicht projekte" {
  run grep -rn --include='*.md' --include='*.sh' --include='*.ps1' -i '~/projekte\|\\Projekte' \
    "$REPO_ROOT/README.md" "$REPO_ROOT/README.de.md" "$REPO_ROOT/docs" "$REPO_ROOT/setup" "$REPO_ROOT/config" "$REPO_ROOT/ideas"
  [ "$status" -ne 0 ] || { echo "Noch deutsch benannt: $output"; return 1; }
}

# --- Konfiguration ------------------------------------------------------

@test "settings.json ist gültiges JSON" {
  jq empty "$REPO_ROOT/config/settings.json"
}

@test "settings.json: Worker bauen auf dem aktuellen Branch auf, Teammates in tmux-Panes" {
  [ "$(jq -r '.worktree.baseRef' "$REPO_ROOT/config/settings.json")" = "head" ]
  [ "$(jq -r '.teammateMode' "$REPO_ROOT/config/settings.json")" = "auto" ]
}

@test "Subagents: Frontmatter mit name (= Dateiname), description und model" {
  local f name
  for f in "$REPO_ROOT"/config/agents/*.md; do
    name="$(basename "$f" .md)"
    head -1 "$f" | grep -qx -- '---' || { echo "$f: kein Frontmatter"; return 1; }
    grep -qx "name: $name" "$f"     || { echo "$f: name passt nicht"; return 1; }
    grep -q  '^description: .\+' "$f" || { echo "$f: description fehlt"; return 1; }
    grep -q  '^model: ' "$f"        || { echo "$f: model fehlt"; return 1; }
  done
}

@test "Setup verlinkt nur Dateien, die es im Repo wirklich gibt" {
  local src
  while read -r src; do
    [ -e "$REPO_ROOT/$src" ] || { echo "fehlt: $src"; return 1; }
  done < <(grep -o 'REPO_DIR/[^"]*' "$REPO_ROOT/setup/02-wsl.sh" | sed 's#REPO_DIR/##' | grep -v '\*' | sort -u)
}

# --- Doku passt zum Code ------------------------------------------------

@test "README dokumentiert jeden ai-Unterbefehl" {
  local cmd
  for cmd in task cloud awake review list stop clean init doctor playground office help; do
    grep -q "^    $cmd)\|^    $cmd|" "$REPO_ROOT/bin/ai" || continue
    grep -q "ai $cmd" "$REPO_ROOT/README.md" || { echo "README erwähnt 'ai $cmd' nicht"; return 1; }
  done
}

@test "README erklärt, wie man die Tests startet" {
  grep -q "make test" "$REPO_ROOT/README.md"
}

# --- Dateiformate (Windows/Linux) ---------------------------------------

@test "PowerShell-Skript hat UTF-8-BOM (sonst kaputte Umlaute in PowerShell 5.1)" {
  [ "$(head -c 3 "$REPO_ROOT/setup/01-windows.ps1" | od -An -tx1 | tr -d ' ')" = "efbbbf" ]
}

@test ".gitattributes: Shell-Skripte LF, PowerShell CRLF" {
  grep -q '^\*\.sh .*eol=lf' "$REPO_ROOT/.gitattributes"
  grep -q '^bin/\* .*eol=lf' "$REPO_ROOT/.gitattributes"
  grep -q '^\*\.ps1 .*eol=crlf' "$REPO_ROOT/.gitattributes"
}

@test "Shell-Skripte enthalten keine Windows-Zeilenenden" {
  if grep -l $'\r' "$REPO_ROOT"/bin/ai "$REPO_ROOT"/setup/*.sh "$REPO_ROOT"/scripts/*.sh "$REPO_ROOT"/.githooks/*; then return 1; fi
}

@test "Ausführbare Skripte sind ausführbar" {
  [ -x "$REPO_ROOT/bin/ai" ]
  [ -x "$REPO_ROOT/setup/02-wsl.sh" ]
}

# --- Lint -------------------------------------------------------------

@test "shellcheck: keine Warnungen" {
  command -v shellcheck >/dev/null || skip "shellcheck nicht installiert"
  shellcheck -S warning "$REPO_ROOT/bin/ai" "$REPO_ROOT"/setup/*.sh \
    "$REPO_ROOT"/scripts/*.sh "$REPO_ROOT"/.githooks/*
}

@test "bash -n: alle Skripte sind syntaktisch korrekt" {
  local f
  for f in "$REPO_ROOT/bin/ai" "$REPO_ROOT"/setup/*.sh "$REPO_ROOT"/scripts/*.sh; do
    bash -n "$f"
  done
}

# --- Menschlich schreiben -----------------------------------------------

@test "Regel: CLAUDE.md verlangt menschlichen Schreibstil mit stop-slop und humanizer" {
  grep -q "wie ein Mensch, nicht wie eine KI" "$REPO_ROOT/config/CLAUDE.md"
  grep -q "stop-slop" "$REPO_ROOT/config/CLAUDE.md"
  grep -q "/humanizer" "$REPO_ROOT/config/CLAUDE.md"
}

@test "Setup installiert beide Schreib-Skills" {
  grep -q "install_skill blader/humanizer humanizer" "$REPO_ROOT/setup/02-wsl.sh"
  grep -q "install_skill hardikpandya/stop-slop stop-slop" "$REPO_ROOT/setup/02-wsl.sh"
}

# --- Weiterarbeiten im Standby -----------------------------------------

@test "Regel: CLAUDE.md schickt lange Aufgaben in die Cloud, wenn ich weg bin" {
  grep -q "Wenn ich weg bin" "$REPO_ROOT/config/CLAUDE.md"
  grep -q 'ai cloud' "$REPO_ROOT/config/CLAUDE.md"
}

@test "Regel: 'ai cloud' ist ohne Rückfrage erlaubt" {
  jq -r '.permissions.allow[]' "$REPO_ROOT/config/settings.json" | grep -qx 'Bash(ai cloud \*)'
}

@test "Windows-Setup fragt vor dem Ändern der Zuklapp-Einstellung (nur Netzbetrieb)" {
  grep -q 'Read-Host' "$REPO_ROOT/setup/01-windows.ps1"
  grep -q 'setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0' "$REPO_ROOT/setup/01-windows.ps1"
  if grep -q 'setdcvalueindex' "$REPO_ROOT/setup/01-windows.ps1"; then return 1; fi
}

# --- Nichts löschen ohne Erlaubnis -------------------------------------

# Alle Befehle, die Daten löschen oder unwiderruflich verändern
DESTRUCTIVE_RULES=(
  "Bash(rm *)" "Bash(rmdir *)" "Bash(unlink *)" "Bash(shred *)" "Bash(truncate *)"
  "Bash(find * -delete*)"
  "Bash(git clean *)" "Bash(git reset --hard*)" "Bash(git checkout -- *)" "Bash(git restore *)"
  "Bash(git branch -d *)" "Bash(git branch -D *)" "Bash(git branch --delete *)"
  "Bash(git stash drop *)" "Bash(git stash clear*)" "Bash(git worktree remove *)"
  "Bash(git push * --delete *)" "Bash(git push --force-with-lease *)"
  "Bash(git rebase *)" "Bash(git filter-branch *)"
  "Bash(gh repo delete *)" "Bash(gh release delete *)" "Bash(claude rm *)"
)

@test "Regel: jedes Löschen fragt vorher nach (permissions.ask)" {
  local ask rule
  ask="$(jq -r '.permissions.ask[]' "$REPO_ROOT/config/settings.json")"
  for rule in "${DESTRUCTIVE_RULES[@]}"; do
    grep -qxF "$rule" <<<"$ask" || { echo "fehlt in permissions.ask: $rule"; return 1; }
  done
}

@test "Regel: keine allow-Regel erlaubt Löschen ohne Rückfrage" {
  local allow
  allow="$(jq -r '.permissions.allow[]' "$REPO_ROOT/config/settings.json")"
  # Breite Regeln, die rm, git reset, git clean, git branch -D usw. miterlauben würden
  if grep -E '^Bash\((rm|rmdir|unlink|shred|truncate|find|git clean|git reset|git restore|git stash|git rebase|git branch|git push|gh|claude)( \*)?\)$' <<<"$allow"; then return 1; fi
  if grep -E '^Bash\(\*\)$|^Bash$' <<<"$allow"; then return 1; fi
}

@test "Regel: Force-Push bleibt ganz verboten" {
  jq -r '.permissions.deny[]' "$REPO_ROOT/config/settings.json" | grep -qxF 'Bash(git push --force *)'
}

@test "Regel: kein Agent startet mit abgeschalteten Rückfragen" {
  if grep -rn -- '--dangerously-skip-permissions\|bypassPermissions\|"defaultMode": *"auto"' \
    "$REPO_ROOT/bin" "$REPO_ROOT/config" "$REPO_ROOT/setup"; then return 1; fi
}

@test "Regel: CLAUDE.md verlangt ausdrückliche Erlaubnis vor dem Löschen" {
  grep -q "Nichts löschen oder unwiderruflich ändern ohne Maximilians ausdrückliche Erlaubnis" "$REPO_ROOT/config/CLAUDE.md"
  grep -q "Ein Ja gilt nur für diesen einen Schritt" "$REPO_ROOT/config/CLAUDE.md"
}

@test "Eigene Skripte löschen nichts: Setup sichert statt zu überschreiben, ai nutzt kein rm" {
  # Hinweistexte (info/echo/warn/Kommentare) zählen nicht, nur ausgeführte Befehle
  local hits
  hits="$(grep -nE '(^|[;&| ])rm( |$)|git (clean|reset --hard|branch -[dD])|worktree remove' \
    "$REPO_ROOT/bin/ai" "$REPO_ROOT/setup/02-wsl.sh" | grep -vE ':[0-9]+:\s*(#|info |echo |warn |die )' || true)"
  [ -z "$hits" ] || { echo "$hits"; return 1; }
  grep -q 'mv "$dst" "$dst.bak-$STAMP"' "$REPO_ROOT/setup/02-wsl.sh"
}

@test "Regel: Agenten dürfen keine Zugangsdaten lesen (SSH, AWS, GitHub-Token, Logins)" {
  local deny rule
  deny="$(jq -r '.permissions.deny[]' "$REPO_ROOT/config/settings.json")"
  for rule in "Read(.env)" "Read(.env.*)" "Read(!.env.example)" "Read(~/.ssh/**)" "Read(~/.aws/**)" "Read(~/.config/gh/**)" \
              "Read(~/.claude/.credentials.json)" "Read(~/.codex/auth.json)"; do
    grep -qxF "$rule" <<<"$deny" || { echo "fehlt in permissions.deny: $rule"; return 1; }
  done
}

@test "Regel: settings.json wird nie ins Home verlinkt (Claude Code schreibt selbst hinein)" {
  if grep -n 'backup_and_link .*settings.json' "$REPO_ROOT/setup/02-wsl.sh"; then return 1; fi
  grep -q 'claude-settings.sh" apply' "$REPO_ROOT/setup/02-wsl.sh"
}

@test "Regel: MERGEN gilt nur für den geprüften Commit, Exit-Codes sind erklärt" {
  grep -q "Ein MERGEN zählt nur für den Commit, den Codex wirklich geprüft hat" "$REPO_ROOT/config/CLAUDE.md"
  grep -q "0 = MERGEN, 2 = NACHARBEIT, 1 = kein gültiges Review" "$REPO_ROOT/config/CLAUDE.md"
}

@test "Testsuite: kein Test schaltet die Fehlerprüfung ab (set +e)" {
  # Bis 07.12.2026 stand 'set +e' im setup der Unit-Tests. Dann zählte in bats nur die
  # letzte Zeile jedes Tests, und ein kaputter Test lief grün durch.
  local hits
  # Nur echte Befehle zählen: Kommentarzeilen und diese Prüfung selbst ausnehmen
  hits="$(grep -rnE 'set [+][a-z]*e' "$REPO_ROOT/tests" | grep -vE ':[0-9]+:\s*(#|@test)' | grep -v 'grep -rnE' || true)"
  [ -z "$hits" ] || { echo "$hits"; return 1; }
}

@test "Regel: README gibt es auf Englisch und Deutsch, mit Umschalter" {
  [ -f "$REPO_ROOT/README.md" ] && [ -f "$REPO_ROOT/README.de.md" ]
  grep -q "(README.de.md)" "$REPO_ROOT/README.md"
  grep -q "(README.md)" "$REPO_ROOT/README.de.md"
}

@test "Regel: README.de.md dokumentiert dieselben ai-Unterbefehle" {
  local cmd
  for cmd in task cloud awake review list stop clean init doctor playground office help; do
    grep -q "ai $cmd" "$REPO_ROOT/README.md" || continue
    grep -q "ai $cmd" "$REPO_ROOT/README.de.md" || { echo "README.de.md erwähnt 'ai $cmd' nicht"; return 1; }
  done
}
