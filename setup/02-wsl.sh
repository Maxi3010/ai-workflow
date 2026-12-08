#!/usr/bin/env bash
# =====================================================================
#  ai-workflow  |  Schritt 2: Linux-Umgebung in WSL (Ubuntu)
#
#  Ausführen im Ubuntu-Terminal:
#    bash ~/projects/ai-workflow/setup/02-wsl.sh
#
#  Idempotent: kann beliebig oft erneut laufen. Bestehende Konfigs
#  werden vorher als *.bak-<datum> gesichert.
# =====================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"

step() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
ok()   { printf '    \033[32mOK\033[0m  %s\n' "$*"; }
warn() { printf '    \033[33m!!\033[0m  %s\n' "$*"; }

backup_and_link() {
  # $1 = Quelle im Repo, $2 = Ziel im Home
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    ok "$dst ist bereits verlinkt"
    return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mv "$dst" "$dst.bak-$STAMP"
    warn "Alte Datei gesichert: $dst.bak-$STAMP"
  fi
  ln -s "$src" "$dst"
  ok "$dst -> $src"
}

# Programm vorhanden – aber nur, wenn es ein Linux-Programm ist. In WSL hängt Windows seinen
# PATH an (/mnt/c/...); ein npm oder claude von dort würde nach Windows installieren.
have() {
  local p
  p="$(command -v "$1" 2>/dev/null)" || return 1
  case "$p" in /mnt/*) return 1 ;; esac
}

# Zeile dauerhaft in die Startdatei(en) der Shell schreiben: bash und zsh.
# Bestehende Dateien werden nur ergänzt, nie überschrieben.
add_to_shell_rc() {
  local line="$1" rc wrote=0
  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    # .zshrc nur, wenn es sie gibt oder zsh die Login-Shell ist
    if [ "$rc" = "$HOME/.zshrc" ] && [ ! -e "$rc" ] && [ "$(basename "${SHELL:-bash}")" != zsh ]; then
      continue
    fi
    grep -qxF "$line" "$rc" 2>/dev/null && continue
    printf '\n# ai-workflow\n%s\n' "$line" >> "$rc"
    ok "$(basename "$rc") ergänzt: $line"
    wrote=1
  done
  [ "$wrote" -eq 1 ] || ok "Shell-Startdateien sind schon eingerichtet"
}

if grep -qi microsoft /proc/version 2>/dev/null; then
  ok "WSL erkannt"
else
  warn "Kein WSL erkannt – Skript läuft trotzdem (funktioniert auf jedem Ubuntu/Debian)"
fi

# --- 1. Pakete --------------------------------------------------------
step "Basis-Pakete (tmux, git, gh, ripgrep, fzf, jq, Test-Tools …)"
sudo apt-get update -qq
# bubblewrap: Sandbox für Codex · wslu: wslview öffnet Links korrekt im Windows-Browser
sudo apt-get install -y -qq tmux git curl ripgrep fzf jq unzip build-essential bats shellcheck bubblewrap >/dev/null
if grep -qi microsoft /proc/version 2>/dev/null; then
  sudo apt-get install -y -qq wslu >/dev/null 2>&1 || warn "wslu nicht installierbar – Login-Links ggf. von Hand kopieren"
fi
if ! have gh; then
  sudo apt-get install -y -qq gh >/dev/null 2>&1 || warn "gh (GitHub CLI) nicht über apt verfügbar – siehe https://cli.github.com"
fi
ok "Pakete installiert: $(tmux -V), $(git --version | cut -d' ' -f3)"

# Installer landen in ~/.local/bin: für dieses Skript sofort in den PATH,
# dauerhaft für bash und zsh über die Startdateien.
step "PATH"
export PATH="$HOME/.local/bin:$PATH"
# shellcheck disable=SC2016  # $HOME/$PATH sollen erst in der Shell aufgelöst werden
add_to_shell_rc 'export PATH="$HOME/.local/bin:$PATH"'
# Unter WSL schneidet der Umweg über cmd.exe lange Login-Links am ersten '&' ab
# ("Fehlender client_id Parameter"). wslview reicht den Link vollständig weiter.
if have wslview; then
  add_to_shell_rc 'export BROWSER=wslview'
  export BROWSER=wslview
fi
FAILED=()

# --- 2. Claude Code ---------------------------------------------------
step "Claude Code"
if have claude; then
  ok "Claude Code ist bereits installiert: $(claude --version 2>/dev/null || echo '?')"
else
  curl -fsSL https://claude.ai/install.sh | bash || true
  # Erfolg erst melden, wenn das Programm wirklich da ist
  if have claude; then
    ok "Claude Code installiert"
  else
    warn "Claude Code konnte nicht installiert werden – siehe https://code.claude.com/docs/en/quickstart"
    FAILED+=("Claude Code")
  fi
fi

# --- 2a. Node.js (für ai office und als npm-Plan-B für Codex) --------
# Ohne Linux-Node greift WSL auf das Node aus Windows zurück (/mnt/c/...). Dann läuft
# z. B. das Pixel-Büro unter Windows und sieht die Agenten in WSL nicht.
step "Node.js"
node_major() { node -v 2>/dev/null | sed 's/^v//; s/\..*//'; }
if have node && [ "$(node_major)" -ge 20 ] 2>/dev/null; then
  ok "Node.js $(node -v) ist bereits installiert"
else
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash - >/dev/null 2>&1 \
    && sudo apt-get install -y -qq nodejs >/dev/null 2>&1 || true
  hash -r
  if have node && [ "$(node_major)" -ge 20 ] 2>/dev/null; then
    ok "Node.js $(node -v) installiert"
  else
    warn "Node.js 20+ konnte nicht installiert werden (nur für ai office nötig) – siehe https://nodejs.org"
    FAILED+=("Node.js")
  fi
fi

# --- 2b. OpenAI Codex CLI (ChatGPT Pro) ------------------------------
step "Codex CLI"
if have codex; then
  ok "Codex ist bereits installiert"
else
  # CODEX_NON_INTERACTIVE: keine Rückfrage "Start Codex now?" mitten im Setup
  curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_NON_INTERACTIVE=1 sh || true
  # Plan B: npm – aber nur ein Linux-npm (mit node), nie das npm aus Windows
  if ! have codex; then
    if have npm && have node; then
      warn "Codex-Installer fehlgeschlagen – versuche npm"
      npm install -g @openai/codex >/dev/null 2>&1 || true
    elif command -v npm >/dev/null 2>&1; then
      warn "Nur das npm aus Windows gefunden ($(command -v npm)) – wird nicht benutzt"
    fi
  fi
  if have codex; then
    ok "Codex installiert (Login beim ersten Start: 'Sign in with ChatGPT')"
  else
    warn "Codex konnte nicht installiert werden – Installer prüfen: https://github.com/openai/codex"
    FAILED+=("Codex")
  fi
fi

# --- 3. Konfiguration verlinken --------------------------------------
# Symlinks statt Kopien: Änderungen im Repo wirken sofort, und
# 'git diff' zeigt, wie sich mein Setup über die Zeit entwickelt.
step "Konfiguration verlinken"
backup_and_link "$REPO_DIR/config/tmux.conf"      "$HOME/.tmux.conf"
# settings.json wird kopiert und zusammengeführt, nicht verlinkt: Claude Code schreibt
# selbst hinein, und mit einem Link landete das im Repo (siehe scripts/claude-settings.sh)
while IFS= read -r line; do ok "$line"; done < <(bash "$REPO_DIR/scripts/claude-settings.sh" apply)
backup_and_link "$REPO_DIR/config/CLAUDE.md"      "$HOME/.claude/CLAUDE.md"
# Dieselben Regeln für Codex: eine Datei, zwei Tools
backup_and_link "$REPO_DIR/config/CLAUDE.md"      "$HOME/.codex/AGENTS.md"
mkdir -p "$HOME/.claude/agents"
for f in "$REPO_DIR"/config/agents/*.md; do
  backup_and_link "$f" "$HOME/.claude/agents/$(basename "$f")"
done
mkdir -p "$HOME/.local/bin"
backup_and_link "$REPO_DIR/bin/ai" "$HOME/.local/bin/ai"
chmod +x "$REPO_DIR/bin/ai"

# --- 3b. Schreib-Skills: klingen wie ein Mensch, nicht wie KI --------
# Werden geklont (nicht kopiert): jeder Setup-Lauf holt mit git pull den neuesten Stand.
# Beide Tools lesen Skills als Ordner mit SKILL.md – ein Klon, zwei Symlinks.
step "Schreib-Skills (humanizer, stop-slop)"
SKILL_BASE_URL="${AI_SKILL_BASE_URL:-https://github.com}"
SKILL_HOME="$HOME/.local/share/ai-skills"
install_skill() {
  # $1 = owner/repo, $2 = Skill-Name
  local repo="$1" name="$2" dir="$SKILL_HOME/$2"
  if [ -d "$dir/.git" ]; then
    git -C "$dir" pull -q --ff-only && ok "$name aktualisiert" || warn "$name: Update fehlgeschlagen"
  else
    mkdir -p "$SKILL_HOME"
    if git clone -q --depth 1 "$SKILL_BASE_URL/$repo" "$dir"; then
      ok "$name installiert ($repo)"
    else
      warn "$name: Klonen fehlgeschlagen – übersprungen"; return 0
    fi
  fi
  backup_and_link "$dir" "$HOME/.claude/skills/$name"
  backup_and_link "$dir" "$HOME/.codex/skills/$name"
}
install_skill blader/humanizer humanizer
install_skill hardikpandya/stop-slop stop-slop

# --- 4. Git-Grundeinstellungen ---------------------------------------
step "Git"
if [ -z "$(git config --global user.name || true)" ]; then
  read -rp "    Git-Name (z. B. Maximilian Knapp): " gname
  git config --global user.name "$gname"
fi
if [ -z "$(git config --global user.email || true)" ]; then
  read -rp "    Git-E-Mail: " gmail
  git config --global user.email "$gmail"
fi
git config --global init.defaultBranch main
git config --global pull.rebase true
# Windows-Zeilenenden nicht in Linux-Repos schleppen
git config --global core.autocrlf input
# Immer den neuesten Stand holen, verwaiste Remote-Branches aufräumen
git config --global fetch.prune true
ok "Git konfiguriert als $(git config --global user.name)"

# Hook gegen KI-Wasserzeichen in Commits dieses Repos
git -C "$REPO_DIR" config core.hooksPath .githooks
ok "commit-msg-Hook aktiv (keine KI-Attribution in Commits)"

# --- 5. Projekt-Ordner (englische Namen) -----------------------------
step "Projekt-Ordner"
mkdir -p "$HOME/projects"
ok "$HOME/projects angelegt (hier liegen Repos für die Agenten-Arbeit)"
# Windows-Projekte bequem erreichbar machen: ~/win-projects -> C:\Users\<ich>\Projects
if command -v wslpath >/dev/null 2>&1 && command -v cmd.exe >/dev/null 2>&1; then
  winprofile="$(wslpath "$(cmd.exe /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')" 2>/dev/null || true)"
  if [ -n "$winprofile" ] && [ -d "$winprofile/Projects" ] && [ ! -e "$HOME/win-projects" ]; then
    ln -s "$winprofile/Projects" "$HOME/win-projects"
    ok "$HOME/win-projects -> $winprofile/Projects"
  fi
fi

# --- 6. Abschluss -----------------------------------------------------
if [ "${#FAILED[@]}" -gt 0 ]; then
  step "Fertig, aber mit Problemen"
  warn "Nicht installiert: ${FAILED[*]} – Skript nach der Behebung einfach erneut starten."
else
  step "Fertig"
fi
SH="$(basename "${SHELL:-bash}")"
cat <<EOF

  Nächste Schritte (einmalig):
    1) exec $SH                  # neue Shell, damit PATH stimmt
    2) gh auth login             # GitHub verbinden (HTTPS + Browser)
    3) claude                    # einmal starten -> im Browser einloggen
                                 # (Pro-Abo), dann /exit
    4) codex                     # "Sign in with ChatGPT" (Pro), dann /quit
    5) ai doctor                 # prüft, ob alles richtig eingerichtet ist

  Danach täglich:
    cd ~/projects/<repo>
    ai                           # Cockpit: Orchestrator + Agenten in tmux

  Hilfe:  ai help
EOF
