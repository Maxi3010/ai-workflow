#!/usr/bin/env bash
# =====================================================================
#  Prüft Commit-Nachrichten auf KI-"Wasserzeichen" (Attribution).
#
#    check-no-ai-attribution.sh <datei>      eine Commit-Message-Datei prüfen
#    check-no-ai-attribution.sh --history    ganze Historie: Texte UND Autor/Committer
#    check-no-ai-attribution.sh --identity   Identität des nächsten Commits (pre-commit)
#    ... | check-no-ai-attribution.sh -      Nachricht von stdin prüfen
#
#  Exit 0 = sauber, Exit 1 = Wasserzeichen gefunden (mit Fundstelle).
#  Genutzt vom commit-msg-Hook, von den Tests und von der CI.
# =====================================================================
set -euo pipefail

# Zeilen, die eine KI-Attribution darstellen (Groß-/Kleinschreibung egal)
PATTERN='(co-authored-by:.*(claude|anthropic|codex|chatgpt|openai|copilot))|(^claude-session:)|(generated (with|by) \[?(claude|codex|chatgpt))|(🤖 generated)|(claude\.ai/code/session_)'

# Identitäten, die nicht als Autor oder Committer auftauchen dürfen. Seit 07.12.2026:
# 12 Commits trugen "Claude <noreply@anthropic.com>" als Autor, GitHub listete
# claude als Contributor – die Prüfung sah bis dahin nur die Commit-Texte.
IDENT_PATTERN='(^|[^a-z])(claude|anthropic|codex|chatgpt|openai|copilot)([^a-z]|$)|noreply@anthropic\.com|@openai\.com'

check_ident() {
  # $1 = Beschriftung, $2 = "Name <mail>"
  if grep -qiE "$IDENT_PATTERN" <<<"$2"; then
    printf 'KI-Identität als %s: %s\n' "$1" "$2" >&2
    return 1
  fi
}

check_text() {
  # $1 = Beschriftung für die Fehlermeldung, stdin = Text
  local label="$1" hits
  hits="$(grep -inE "$PATTERN" || true)"
  if [ -n "$hits" ]; then
    printf 'KI-Wasserzeichen gefunden in %s:\n%s\n' "$label" "$hits" >&2
    return 1
  fi
}

case "${1:-}" in
  --history)
    status=0
    while IFS= read -r sha; do
      git log -1 --format=%B "$sha" | check_text "Commit ${sha:0:7}" || status=1
      check_ident "Autor in ${sha:0:7}" "$(git log -1 --format='%an <%ae>' "$sha")" || status=1
      check_ident "Committer in ${sha:0:7}" "$(git log -1 --format='%cn <%ce>' "$sha")" || status=1
    done < <(git rev-list HEAD 2>/dev/null || true)
    exit "$status"
    ;;
  --identity)
    status=0
    check_ident "Autor" "$(git var GIT_AUTHOR_IDENT | sed 's/ [0-9]* [+-][0-9]*$//')" || status=1
    check_ident "Committer" "$(git var GIT_COMMITTER_IDENT | sed 's/ [0-9]* [+-][0-9]*$//')" || status=1
    if [ "$status" -ne 0 ]; then
      echo "→ Eigene Identität setzen: git config user.name \"Dein Name\"; git config user.email \"…\"" >&2
    fi
    exit "$status"
    ;;
  -|"")
    check_text "stdin"
    ;;
  *)
    # Kommentarzeilen (#) ignoriert git ohnehin – hier auch.
    grep -v '^#' "$1" | check_text "$1" || {
      echo "→ Bitte die Zeile(n) entfernen. Commits in diesem Repo tragen keine KI-Attribution." >&2
      exit 1
    }
    ;;
esac
