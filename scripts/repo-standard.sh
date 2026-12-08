#!/usr/bin/env bash
# =====================================================================
#  Projektstandard für meine GitHub-Repos: Doku auf Englisch zuerst,
#  Deutsch als zweite Sprache.
#
#    repo-standard.sh check [repo-ordner]    prüfen, ob das Repo dem Standard folgt
#    repo-standard.sh switch [repo-ordner]   Sprachumschalter in README.md und README.de.md setzen
#
#  Der Standard (siehe docs/repo-standard.md):
#    - README.md ist Englisch, README.de.md ist die deutsche Fassung
#    - direkt unter der ersten Überschrift steht in beiden der Umschalter
#        README.md:     **English** · [Deutsch](README.de.md)
#        README.de.md:  [English](README.md) · **Deutsch**
# =====================================================================
set -euo pipefail

EN_SWITCH='**English** · [Deutsch](README.de.md)'
DE_SWITCH='[English](README.md) · **Deutsch**'

has_switch() { grep -qF "$2" "$1"; }

add_switch() {
  # $1 = Datei, $2 = Umschalter; fügt ihn nach der ersten "# "-Überschrift ein
  local file="$1" line="$2"
  has_switch "$file" "$line" && return 0
  if ! grep -q '^# ' "$file"; then
    printf '%s\n\n' "$line" | cat - "$file" > "$file.tmp" && mv "$file.tmp" "$file"
    return 0
  fi
  awk -v sw="$line" '
    !done && /^# / { print; print ""; print sw; done=1; next }
    { print }
  ' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
}

cmd_check() {
  local dir="${1:-.}" status=0
  [ -f "$dir/README.md" ]    || { echo "README.md fehlt"; status=1; }
  [ -f "$dir/README.de.md" ] || { echo "README.de.md (deutsche Fassung) fehlt"; status=1; }
  if [ -f "$dir/README.md" ] && ! has_switch "$dir/README.md" "$EN_SWITCH"; then
    echo "README.md: Sprachumschalter fehlt"; status=1
  fi
  if [ -f "$dir/README.de.md" ] && ! has_switch "$dir/README.de.md" "$DE_SWITCH"; then
    echo "README.de.md: Sprachumschalter fehlt"; status=1
  fi
  [ "$status" -eq 0 ] && echo "ok: $(basename "$(cd "$dir" && pwd)") folgt dem Projektstandard"
  return "$status"
}

cmd_switch() {
  local dir="${1:-.}"
  [ -f "$dir/README.md" ] && add_switch "$dir/README.md" "$EN_SWITCH"
  [ -f "$dir/README.de.md" ] && add_switch "$dir/README.de.md" "$DE_SWITCH"
  return 0
}

case "${1:-}" in
  check)  shift; cmd_check "$@" ;;
  switch) shift; cmd_switch "$@" ;;
  *) sed -n '3,14p' "$0" | sed 's/^#  \{0,1\}//'; exit 2 ;;
esac
