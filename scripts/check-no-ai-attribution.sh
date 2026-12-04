#!/usr/bin/env bash
# =====================================================================
#  Prüft Commit-Nachrichten auf KI-"Wasserzeichen" (Attribution).
#
#    check-no-ai-attribution.sh <datei>      eine Commit-Message-Datei prüfen
#    check-no-ai-attribution.sh --history    die ganze Git-Historie prüfen
#    ... | check-no-ai-attribution.sh -      Nachricht von stdin prüfen
#
#  Exit 0 = sauber, Exit 1 = Wasserzeichen gefunden (mit Fundstelle).
#  Genutzt vom commit-msg-Hook, von den Tests und von der CI.
# =====================================================================
set -euo pipefail

# Zeilen, die eine KI-Attribution darstellen (Groß-/Kleinschreibung egal)
PATTERN='(co-authored-by:.*(claude|anthropic|codex|chatgpt|openai|copilot))|(^claude-session:)|(generated (with|by) \[?(claude|codex|chatgpt))|(🤖 generated)|(claude\.ai/code/session_)'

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
    done < <(git rev-list HEAD 2>/dev/null || true)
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
