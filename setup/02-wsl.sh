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

if grep -qi microsoft /proc/version 2>/dev/null; then
  ok "WSL erkannt"
else
  warn "Kein WSL erkannt – Skript läuft trotzdem (funktioniert auf jedem Ubuntu/Debian)"
fi

# --- 1. Pakete --------------------------------------------------------
step "Basis-Pakete (tmux, git, gh, ripgrep, fzf, jq, Test-Tools …)"
sudo apt-get update -qq
sudo apt-get install -y -qq tmux git curl ripgrep fzf jq unzip build-essential bats shellcheck >/dev/null
if ! command -v gh >/dev/null 2>&1; then
  sudo apt-get install -y -qq gh >/dev/null 2>&1 || warn "gh (GitHub CLI) nicht über apt verfügbar – siehe https://cli.github.com"
fi
ok "Pakete installiert: $(tmux -V), $(git --version | cut -d' ' -f3)"

# --- 2. Claude Code ---------------------------------------------------
step "Claude Code"
if command -v claude >/dev/null 2>&1; then
  ok "Claude Code ist bereits installiert: $(claude --version 2>/dev/null || echo '?')"
else
  curl -fsSL https://claude.ai/install.sh | bash
  ok "Claude Code installiert"
fi
# --- 2b. OpenAI Codex CLI (ChatGPT Pro) ------------------------------
step "Codex CLI"
if command -v codex >/dev/null 2>&1; then
  ok "Codex ist bereits installiert"
else
  curl -fsSL https://chatgpt.com/codex/install.sh | sh || warn "Codex-Installation fehlgeschlagen – später: npm install -g @openai/codex"
  ok "Codex installiert (Login beim ersten Start: 'Sign in with ChatGPT')"
fi

case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"
     export PATH="$HOME/.local/bin:$PATH"
     ok "\$HOME/.local/bin zum PATH hinzugefügt" ;;
esac

# --- 3. Konfiguration verlinken --------------------------------------
# Symlinks statt Kopien: Änderungen im Repo wirken sofort, und
# 'git diff' zeigt, wie sich mein Setup über die Zeit entwickelt.
step "Konfiguration verlinken"
backup_and_link "$REPO_DIR/config/tmux.conf"      "$HOME/.tmux.conf"
backup_and_link "$REPO_DIR/config/settings.json"  "$HOME/.claude/settings.json"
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
step "Fertig"
cat <<EOF

  Nächste Schritte (einmalig):
    1) exec bash                 # neue Shell, damit PATH stimmt
    2) gh auth login             # GitHub verbinden (HTTPS + Browser)
    3) claude                    # einmal starten -> im Browser einloggen
                                 # (Pro-Abo), dann /exit
    4) codex                     # "Sign in with ChatGPT" (Pro), dann /quit

  Danach täglich:
    cd ~/projects/<repo>
    ai                           # Cockpit: Orchestrator + Agenten in tmux

  Hilfe:  ai help
EOF
