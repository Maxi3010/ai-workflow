# Gemeinsame Test-Hilfen: jede Test-Datei lädt diese Datei mit `load ../helpers`.
#
# Jeder Test läuft in einer Sandbox:
#   - eigenes $HOME (keine echte ~/.tmux.conf, ~/.claude, ~/.gitconfig)
#   - eigener tmux-Server (TMUX_TMPDIR), wird nach dem Test beendet
#   - Attrappen ("Stubs") für claude, codex, gh, sudo, apt-get, curl,
#     die ihre Aufrufe in $CALLS protokollieren statt etwas zu tun

REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/../.." && pwd)"
AI="$REPO_ROOT/bin/ai"

sandbox_setup() {
  export SANDBOX="$BATS_TEST_TMPDIR/sandbox"
  export HOME="$SANDBOX/home"
  export STUBS="$SANDBOX/stubs"
  export CALLS="$SANDBOX/calls.log"
  export TMUX_TMPDIR="$SANDBOX/tmux"
  export AI_NO_ATTACH=1
  unset TMUX AI_AGENTS AI_CODEX
  mkdir -p "$HOME" "$STUBS" "$TMUX_TMPDIR"
  : > "$CALLS"

  # Git-Identität nur für die Sandbox
  export GIT_AUTHOR_NAME="Test" GIT_AUTHOR_EMAIL="test@example.com"
  export GIT_COMMITTER_NAME="Test" GIT_COMMITTER_EMAIL="test@example.com"
  printf '[user]\n\tname = Test\n\temail = test@example.com\n[init]\n\tdefaultBranch = main\n' > "$HOME/.gitconfig"

  # Logging-Stub: protokolliert "<name> <args>", Exit-Code über <NAME>_STUB_EXIT
  local name
  # npm ist immer eine Attrappe: ein echtes npm würde in Tests wirklich installieren
  for name in claude codex gh apt-get curl npm rg bwrap; do
    make_stub "$name"
  done
  # codex exec liefert wie das echte Codex ein Urteil (steuerbar über CODEX_STUB_VERDICT,
  # NONE = kein Urteil). CODEX_STUB_SLEEP verzögert, CODEX_STUB_READ_STDIN liest die
  # Standardeingabe bis zum Ende – so wie codex exec ohne Terminal.
  cat > "$STUBS/codex" <<'STUB'
#!/usr/bin/env bash
echo "codex${*:+ $*}" >> "$CALLS"
if [ "$1" = exec ]; then
  [ -n "${CODEX_STUB_SLEEP:-}" ] && sleep "$CODEX_STUB_SLEEP"
  [ -n "${CODEX_STUB_READ_STDIN:-}" ] && cat >/dev/null
  echo "### Blocker"; echo "Keine."
  [ "${CODEX_STUB_VERDICT:-MERGEN}" = NONE ] || echo "Urteil: ${CODEX_STUB_VERDICT:-MERGEN}"
fi
exit "${CODEX_STUB_EXIT:-0}"
STUB
  chmod +x "$STUBS/codex"
  # sudo führt den Befehl einfach aus (der dann selbst ein Stub ist)
  printf '#!/usr/bin/env bash\nexec "$@"\n' > "$STUBS/sudo"
  chmod +x "$STUBS/sudo"

  # Pane-Shell ohne Profile, damit die Stubs im PATH bleiben
  printf '#!/usr/bin/env bash\nexec bash --noprofile --norc "$@"\n' > "$STUBS/testshell"
  chmod +x "$STUBS/testshell"
  export SHELL="$STUBS/testshell"

  export PATH="$STUBS:$PATH"
}

make_stub() {
  local name="$1" var
  var="$(echo "$name" | tr 'a-z-' 'A-Z_')_STUB_EXIT"
  cat > "$STUBS/$name" <<EOF
#!/usr/bin/env bash
echo "$name\${*:+ \$*}" >> "$CALLS"
exit "\${$var:-0}"
EOF
  chmod +x "$STUBS/$name"
}

remove_stub() { rm -f "$STUBS/$1"; }

sandbox_teardown() {
  tmux kill-server 2>/dev/null || true
}

# Ein Git-Repo mit einem ersten Commit anlegen: new_repo <pfad> [branch]
new_repo() {
  local dir="$1" branch="${2:-main}"
  mkdir -p "$dir"
  git -C "$dir" init -q -b "$branch"
  git -C "$dir" commit -q --allow-empty -m "init"
}

# Branch mit einem Commit: add_branch_commit <repo> <branch>
add_branch_commit() {
  local dir="$1" branch="$2" base
  base="$(git -C "$dir" rev-parse --abbrev-ref HEAD)"
  git -C "$dir" checkout -q -b "$branch"
  # Branch-Namen mit "/" (feat/x) brauchen den Unterordner
  mkdir -p "$(dirname "$dir/$branch.txt")"
  echo "$branch" > "$dir/$branch.txt"
  git -C "$dir" add "$branch.txt"
  git -C "$dir" commit -q -m "feat: $branch"
  git -C "$dir" checkout -q "$base"
}

# Pane-Titel einer tmux-Session als Liste "fenster:titel"
pane_titles() {
  tmux list-panes -s -t "$1" -F '#{window_name}:#{pane_title}'
}

# Warten, bis ein Text im Aufruf-Log auftaucht (Panes starten asynchron)
wait_for_call() {
  local pattern="$1" i
  for i in $(seq 1 50); do
    grep -q -- "$pattern" "$CALLS" 2>/dev/null && return 0
    sleep 0.1
  done
  echo "Aufruf '$pattern' nicht gefunden. Log:" >&2; cat "$CALLS" >&2
  return 1
}
