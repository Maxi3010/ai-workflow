#!/usr/bin/env bats
# Unit-Tests: Erkennung von KI-Wasserzeichen in Commit-Nachrichten.

load ../helpers

CHECK="$REPO_ROOT/scripts/check-no-ai-attribution.sh"

msg() { printf '%s\n' "$@" > "$BATS_TEST_TMPDIR/msg"; }

@test "sauber: normale Commit-Nachricht wird akzeptiert" {
  msg "feat: add review loop" "" "Explains the change in detail."
  run "$CHECK" "$BATS_TEST_TMPDIR/msg"
  [ "$status" -eq 0 ]
}

@test "sauber: menschlicher Co-Autor ist erlaubt" {
  msg "fix: typo" "" "Co-Authored-By: Jane Doe <jane@example.com>"
  run "$CHECK" "$BATS_TEST_TMPDIR/msg"
  [ "$status" -eq 0 ]
}

@test "sauber: das Wort Claude im normalen Text ist erlaubt" {
  msg "docs: explain how Claude orchestrates the agents"
  run "$CHECK" "$BATS_TEST_TMPDIR/msg"
  [ "$status" -eq 0 ]
}

@test "sauber: Kommentarzeilen von git werden ignoriert" {
  msg "feat: x" "# Co-Authored-By: Claude <noreply@anthropic.com>"
  run "$CHECK" "$BATS_TEST_TMPDIR/msg"
  [ "$status" -eq 0 ]
}

@test "abgelehnt: Co-Authored-By Claude" {
  msg "feat: x" "" "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
  run "$CHECK" "$BATS_TEST_TMPDIR/msg"
  [ "$status" -eq 1 ]
  [[ "$output" == *"KI-Wasserzeichen"* ]]
}

@test "abgelehnt: Groß-/Kleinschreibung spielt keine Rolle" {
  msg "feat: x" "" "co-authored-by: claude <noreply@anthropic.com>"
  run "$CHECK" "$BATS_TEST_TMPDIR/msg"
  [ "$status" -eq 1 ]
}

@test "abgelehnt: Claude-Session-Link" {
  msg "feat: x" "" "Claude-Session: https://claude.ai/code/session_abc"
  run "$CHECK" "$BATS_TEST_TMPDIR/msg"
  [ "$status" -eq 1 ]
}

@test "abgelehnt: 'Generated with Claude Code'" {
  msg "feat: x" "" "🤖 Generated with [Claude Code](https://claude.com/claude-code)"
  run "$CHECK" "$BATS_TEST_TMPDIR/msg"
  [ "$status" -eq 1 ]
}

@test "abgelehnt: auch Codex/ChatGPT/Copilot als Co-Autor" {
  local who
  for who in "Codex <codex@openai.com>" "ChatGPT <x@openai.com>" "Copilot <copilot@github.com>"; do
    msg "feat: x" "" "Co-Authored-By: $who"
    run "$CHECK" "$BATS_TEST_TMPDIR/msg"
    [ "$status" -eq 1 ] || { echo "nicht erkannt: $who"; return 1; }
  done
}

@test "stdin-Modus funktioniert" {
  run bash -c "printf 'x\nClaude-Session: y\n' | '$CHECK' -"
  [ "$status" -eq 1 ]
}

@test "--history findet Wasserzeichen in alten Commits" {
  sandbox_setup
  new_repo "$SANDBOX/repo"
  cd "$SANDBOX/repo"
  git commit -q --allow-empty -m "feat: x" -m "Co-Authored-By: Claude <noreply@anthropic.com>"
  git commit -q --allow-empty -m "fix: y"
  run "$CHECK" --history
  [ "$status" -eq 1 ]
  [[ "$output" == *"Commit "* ]]
}

@test "commit-msg-Hook blockiert einen echten Commit mit Wasserzeichen" {
  sandbox_setup
  new_repo "$SANDBOX/repo"
  mkdir -p "$SANDBOX/repo/.githooks" "$SANDBOX/repo/scripts"
  cp "$REPO_ROOT/.githooks/commit-msg" "$SANDBOX/repo/.githooks/"
  cp "$CHECK" "$SANDBOX/repo/scripts/"
  cd "$SANDBOX/repo"
  git config core.hooksPath .githooks
  run git commit --allow-empty -m "feat: x" -m "Co-Authored-By: Claude <noreply@anthropic.com>"
  [ "$status" -ne 0 ]
  run git commit --allow-empty -m "feat: sauber"
  [ "$status" -eq 0 ]
}

@test "--history findet eine KI als Autor oder Committer" {
  sandbox_setup
  new_repo "$SANDBOX/repo"
  cd "$SANDBOX/repo"
  GIT_AUTHOR_NAME=Claude GIT_AUTHOR_EMAIL=noreply@anthropic.com \
    git commit -q --allow-empty -m "feat: sauberer Text"
  run "$CHECK" --history
  [ "$status" -eq 1 ]
  [[ "$output" == *"KI-Identität als Autor"* ]]
}

@test "--history ist grün, wenn nur Menschen committet haben" {
  sandbox_setup
  new_repo "$SANDBOX/repo"
  cd "$SANDBOX/repo"
  GIT_AUTHOR_NAME="Claudia Huber" GIT_AUTHOR_EMAIL=claudia@example.com \
    git commit -q --allow-empty -m "feat: x"
  run "$CHECK" --history
  [ "$status" -eq 0 ]
}

@test "pre-commit-Hook blockiert einen Commit mit KI-Identität" {
  sandbox_setup
  new_repo "$SANDBOX/repo"
  mkdir -p "$SANDBOX/repo/.githooks" "$SANDBOX/repo/scripts"
  cp "$REPO_ROOT/.githooks/pre-commit" "$SANDBOX/repo/.githooks/"
  cp "$CHECK" "$SANDBOX/repo/scripts/"
  cd "$SANDBOX/repo"
  git config core.hooksPath .githooks
  run env GIT_AUTHOR_NAME=Claude GIT_AUTHOR_EMAIL=noreply@anthropic.com git commit --allow-empty -m "feat: x"
  [ "$status" -ne 0 ]
  [[ "$output" == *"KI-Identität"* ]]
  run git commit --allow-empty -m "feat: sauber"
  [ "$status" -eq 0 ]
}
