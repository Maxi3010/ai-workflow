#!/usr/bin/env bash
# =====================================================================
#  Bringt die Regeln aus config/settings.json nach ~/.claude/settings.json.
#
#  Warum kein Symlink: Claude Code schreibt selbst in diese Datei (Theme,
#  Modell, …) und schreibt sie dabei komplett neu. Mit einem Link landete
#  das direkt im Repo, und git pull blieb hängen.
#
#    claude-settings.sh apply    zusammenführen (Repo-Regeln + eigene Einträge)
#    claude-settings.sh check    prüfen, ob alle Repo-Regeln drin sind (Exit 1 = nein)
#
#  Zusammenführen: Einträge aus dem Repo gewinnen, eigene Einträge von
#  Claude Code (theme, model, …) bleiben. Listen unter permissions werden
#  vereinigt, nichts wird daraus entfernt. Vor jeder Änderung gibt es ein
#  Backup *.bak-<datum>; gelöscht wird nichts.
# =====================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
SRC="${AI_SETTINGS_SRC:-$REPO_DIR/config/settings.json}"
DST="${AI_SETTINGS_DST:-$HOME/.claude/settings.json}"
STAMP="$(date +%Y%m%d-%H%M%S)"

command -v jq >/dev/null 2>&1 || { echo "jq fehlt" >&2; exit 2; }

# Reihenfolge-erhaltende Vereinigung zweier Listen
MERGE='
  def union(a; b): reduce ((a // []) + (b // []))[] as $x ([]; if index([$x]) then . else . + [$x] end);
  ($user * $repo)
  | .permissions.allow = union($user.permissions.allow; $repo.permissions.allow)
  | .permissions.ask   = union($user.permissions.ask;   $repo.permissions.ask)
  | .permissions.deny  = union($user.permissions.deny;  $repo.permissions.deny)
'

# Was aus dem Repo in der Zieldatei stehen muss (für check)
MISSING='
  ( ($repo.permissions.deny  // [])[] | select(. as $r | ($user.permissions.deny  // []) | index([$r]) | not) | "deny: \(.)" ),
  ( ($repo.permissions.ask   // [])[] | select(. as $r | ($user.permissions.ask   // []) | index([$r]) | not) | "ask: \(.)" ),
  ( ($repo.permissions.allow // [])[] | select(. as $r | ($user.permissions.allow // []) | index([$r]) | not) | "allow: \(.)" ),
  ( $repo | paths(scalars) | select(.[0] != "permissions" and .[0] != "$schema") as $p
    | select(($user | getpath($p)) != ($repo | getpath($p))) | "\($p | map(tostring) | join(".")): soll \($repo | getpath($p) | tojson)" )
'

read_user() {
  # Inhalt der Zieldatei, {} wenn sie fehlt, leer ist oder kein JSON enthält
  if [ -f "$DST" ] && jq empty "$DST" >/dev/null 2>&1 && [ -s "$DST" ]; then
    cat "$DST"
  else
    echo '{}'
  fi
}

case "${1:-}" in
  apply)
    mkdir -p "$(dirname "$DST")"
    user="$(read_user)"
    if [ -L "$DST" ]; then
      # Alter Stand: Link ins Repo. Link beiseitelegen, nicht löschen.
      mv "$DST" "$DST.bak-$STAMP"
      echo "Link $DST durch eine Kopie ersetzt (Link gesichert als $(basename "$DST").bak-$STAMP)"
      # Der Link zeigte ins Repo – dessen (evtl. umgeschriebener) Inhalt ist kein eigener Stand
      user='{}'
    fi
    merged="$(jq -n --argjson user "$user" --argjson repo "$(cat "$SRC")" "$MERGE")"
    if [ -f "$DST" ] && [ "$(jq -S . "$DST")" = "$(jq -S . <<<"$merged")" ]; then
      echo "Claude-Einstellungen sind schon aktuell"
      exit 0
    fi
    if [ -f "$DST" ]; then
      cp "$DST" "$DST.bak-$STAMP"
      echo "Bisherige Einstellungen gesichert: $(basename "$DST").bak-$STAMP"
    fi
    tmp="$(mktemp "$DST.XXXXXX")"
    jq . <<<"$merged" > "$tmp"
    mv "$tmp" "$DST"
    echo "Claude-Einstellungen aktualisiert: $DST"
    ;;
  check)
    [ -f "$DST" ] || { echo "fehlt: $DST"; exit 1; }
    jq empty "$DST" >/dev/null 2>&1 || { echo "kein gültiges JSON: $DST"; exit 1; }
    missing="$(jq -rn --argjson user "$(cat "$DST")" --argjson repo "$(cat "$SRC")" "$MISSING")"
    if [ -n "$missing" ]; then
      echo "$missing"
      exit 1
    fi
    ;;
  *)
    sed -n '3,16p' "${BASH_SOURCE[0]}" | sed 's/^#  \{0,1\}//'
    exit 2
    ;;
esac
