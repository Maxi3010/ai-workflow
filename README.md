# Wie ich mit KI arbeite

> Ein Orchestrator, mehrere Agenten, ein Terminal.
> Mein reproduzierbares Setup für KI-gestützte Softwareentwicklung auf Windows + WSL2 mit Claude Code und tmux.

Ich bin Maximilian, Informatiker mit Schwerpunkt SAP-Entwicklung (ABAP, SAP BTP, S/4HANA Cloud, CAP).
Dieses Repo dokumentiert, **wie** ich mit KI programmiere – und enthält alles, um das Setup auf einem
neuen Rechner in ~15 Minuten wieder aufzubauen.

---

## Die Idee

Ich tippe nicht mehr jede Zeile selbst. Ich arbeite wie ein Tech Lead:

1. **Ein Orchestrator** (Claude Code, stärkstes Modell) versteht die Aufgabe, plant und zerlegt sie.
2. **Mehrere Agenten** arbeiten parallel an unabhängigen Teilen – jeder in seinem eigenen
   git-Worktree, damit sich niemand gegenseitig Dateien überschreibt.
3. **Ich** entscheide, prüfe Diffs, beantworte Rückfragen und merge.

Der Engpass ist nicht mehr Tippen, sondern **klare Aufträge formulieren und Ergebnisse prüfen**.

```mermaid
flowchart LR
    Ich([Ich]) -->|Ziel, Kontext, Entscheidungen| O[Orchestrator<br/>claude]
    O -->|Plan + Teilaufträge| A1[Agent 1<br/>worktree agent-1]
    O --> A2[Agent 2<br/>worktree agent-2]
    O --> A3[Agent 3<br/>worktree agent-3]
    O -.->|kurze Recherche / Review| S[Subagents<br/>researcher · code-reviewer · test-writer]
    A1 & A2 & A3 -->|Branch / PR + Bericht| R{Review}
    R -->|ok| M[(main)]
    R -->|Nacharbeit| O
```

---

## Das Cockpit

Ein Befehl – `ai` – startet im aktuellen Projekt eine tmux-Session mit zwei Fenstern:

```
Fenster 1 · lead                                        Fenster 2 · agents
┌───────────────────────────┬──────────────────┐        ┌──────────────┬──────────────┐
│ ORCHESTRATOR              │ AGENT VIEW       │        │ AGENT 1      │ AGENT 2      │
│ claude                    │ claude agents    │        │ worktree     │ worktree     │
│                           │ (alle Hinter-    │        │ agent-1      │ agent-2      │
│ hier plane ich und        │  grund-Agenten)  │        ├──────────────┴──────────────┤
│ verteile Aufgaben         ├──────────────────┤        │ AGENT 3                     │
│                           │ SHELL · git      │        │ worktree agent-3            │
└───────────────────────────┴──────────────────┘        └─────────────────────────────┘
```

| Bereich | Was dort läuft | Wofür |
|---|---|---|
| **ORCHESTRATOR** | `claude` | Planen, zerlegen, delegieren, Ergebnisse zusammenführen |
| **AGENT VIEW** | `claude agents` | Status aller Hintergrund-Agenten: arbeitet / braucht mich / fertig |
| **SHELL** | bash | `git`, Tests, schnelle Checks |
| **AGENT 1–N** | `claude --worktree agent-N` | Interaktive Worker, jeder auf eigenem Branch |

---

## Setup

### Voraussetzungen
- Windows 10/11 (64-bit), Admin-Rechte
- Claude-Abo (ich nutze **Pro**) – Login passiert im Browser
- GitHub-Account

### Schritt 1 – Windows (PowerShell als Administrator)

```powershell
git clone https://github.com/Maxi3010/ai-workflow.git
cd ai-workflow
Set-ExecutionPolicy -Scope Process Bypass -Force
.\setup\01-windows.ps1
```

Installiert WSL2 + Ubuntu, Windows Terminal, eine Programmierschrift und legt eine
`.wslconfig` an (8 GB RAM, mirrored networking). **Danach neu starten.**

### Schritt 2 – Ubuntu (WSL)

„Ubuntu“ aus dem Startmenü öffnen, Benutzer anlegen, dann:

```bash
git clone https://github.com/Maxi3010/ai-workflow.git ~/ai-workflow
bash ~/ai-workflow/setup/02-wsl.sh
exec bash
gh auth login      # GitHub verbinden
claude             # einmal einloggen, dann /exit
```

Das Skript installiert tmux, git, GitHub CLI, ripgrep, fzf und **Claude Code**, und **verlinkt**
die Konfiguration aus diesem Repo nach `~` (Symlinks statt Kopien – so ist jede Änderung an
meinem Setup versioniert).

| Datei im Repo | Ziel | Inhalt |
|---|---|---|
| `config/tmux.conf` | `~/.tmux.conf` | Maus, Alt+Pfeile, Pane-Titel, Statusleiste |
| `config/settings.json` | `~/.claude/settings.json` | Berechtigungen, Agent Teams, tmux-Split-Modus |
| `config/CLAUDE.md` | `~/.claude/CLAUDE.md` | Globale Regeln: Sprache, Orchestrator-Rolle, Git-Konventionen |
| `config/agents/*.md` | `~/.claude/agents/` | Eigene Subagents |
| `bin/ai` | `~/.local/bin/ai` | Cockpit-Launcher |

> **Projekte in WSL ablegen**, nicht unter `/mnt/c/...` – das Linux-Dateisystem ist um ein
> Vielfaches schneller. Ich nutze `~/projekte/`. VS Code öffnet sie mit `code .` direkt aus WSL.

---

## Täglicher Workflow

```bash
cd ~/projekte/mein-repo
ai                 # Cockpit starten (oder wieder anhängen)
```

**Beim allerersten Mal in einem Repo:** im ORCHESTRATOR den Trust-Dialog bestätigen,
dann `ai stop && ai` – die Worker brauchen das Vertrauen, um ihre Worktrees anzulegen.

### 1. Planen im Orchestrator

Ich starte mit **Plan-Modus** (`Shift+Tab`), damit erst gedacht und dann gebaut wird:

```text
Ich will eine CSV-Export-Funktion für die Bestellübersicht.
Lies dir zuerst src/orders/ an, dann mach einen Plan, der sich in 3 unabhängige
Teilaufgaben zerlegen lässt (keine zwei Teile fassen dieselbe Datei an).
Für jede Teilaufgabe: Ziel, Dateien, Definition of Done, wie man es testet.
```

### 2. Verteilen – drei Wege, je nach Aufgabe

| Weg | Wann | Wie |
|---|---|---|
| **Subagents** | Kurze, fokussierte Hilfsaufgaben, nur das Ergebnis zählt | Im Orchestrator: *„Lass den researcher klären, wie …“* / *„Lass code-reviewer über den Diff schauen“* |
| **Hintergrund-Agenten** | Unabhängige Aufgaben, die ohne mich laufen können | `ai task "Teilaufgabe 2: …"` oder im AGENT-VIEW-Pane tippen + Enter. Jeder bekommt automatisch einen eigenen Worktree |
| **Worker-Panes** | Aufgaben, bei denen ich mitreden will | Teilauftrag in AGENT 1–3 einfügen (`Alt+2` wechselt ins Fenster) |
| **Agent Teams** *(experimentell)* | Agenten sollen sich gegenseitig abstimmen | *„Spawn 3 teammates: …“* – in tmux bekommt jeder automatisch ein eigenes Pane |

### 3. Überwachen

- **AGENT VIEW** zeigt, wer arbeitet, wer eine Frage hat (gelb) und wer fertig ist (grün).
  `Space` = reinschauen und antworten, `Enter` = voll übernehmen, `←` = zurück.
- Hintergrund-Agenten laufen weiter, auch wenn ich tmux oder das Terminal schließe.

### 4. Prüfen und zusammenführen

```text
Lass code-reviewer die Branches worktree-agent-1 bis -3 gegen main prüfen.
Fass danach zusammen, was gemerged werden kann und was nachgebessert werden muss.
```

Agenten committen auf ihren eigenen Branches und öffnen bei Bedarf Draft-PRs. **Gemerged wird
nur von mir.** Aufräumen: `ai clean`.

---

## Spickzettel

| Befehl | Wirkung |
|---|---|
| `ai` | Cockpit im aktuellen Repo (3 Worker) |
| `ai -n 2` / `ai ~/projekte/x -n 5` | Andere Anzahl Worker / anderes Verzeichnis |
| `ai task "…"` | Hintergrund-Agent losschicken |
| `ai list` | Agent View im Vollbild |
| `ai stop` | Cockpit schließen (Hintergrund-Agenten laufen weiter) |
| `ai clean` | Verwaiste Worktrees aufräumen |

| Taste | Wirkung |
|---|---|
| `Alt+←↑→↓` | Pane wechseln |
| `Alt+1` / `Alt+2` | Fenster *lead* / *agents* |
| `Alt+z` | Pane maximieren / zurück |
| `Ctrl+b` dann `S` | In alle Panes gleichzeitig tippen |
| `Ctrl+b` dann `d` | Cockpit verlassen, alles läuft weiter |
| `Shift+Tab` (in Claude) | Modus wechseln: Manual → Auto-Edit → Plan |
| `Esc` (in Claude) | Agent unterbrechen und umlenken |

Mehr Details: [docs/spickzettel.md](docs/spickzettel.md)

---

## Meine Regeln für gute Agenten-Arbeit

1. **Ein Agent, ein Auftrag, eigene Dateien.** Überschneidungen sind die häufigste Fehlerquelle.
2. **Definition of Done mitgeben.** „Fertig, wenn `npm test` grün ist und der Endpoint 200 liefert.“
3. **Erst planen, dann bauen.** Plan-Modus spart mehr Zeit, als er kostet.
4. **Verifizieren lassen.** Jeder Auftrag endet mit Tests/Linter – nicht mit „sollte passen“.
5. **Ich bleibe Reviewer.** KI schreibt, ich entscheide. Kein Merge ohne gelesenen Diff.
6. **Kontext klein halten.** Lange Chats mit `/clear` beenden, Wissen in `CLAUDE.md` statt im Chat.

### Kontingent (Pro-Abo)

Jeder Agent verbraucht eigenes Kontingent. Mit Pro fahre ich gut mit **Orchestrator + 2–3 Agenten**;
Subagents und Worker laufen auf Sonnet (in `config/agents/*.md` festgelegt). Agent Teams sind
token-hungrig – ich nutze sie gezielt für Reviews und Recherche, nicht für Routine.
Mehr Worker: `AI_AGENTS=5 ai` oder `ai -n 5` (sinnvoll ab Max-Abo).

---

## Repo-Struktur

```
ai-workflow/
├── README.md               ← diese Doku
├── bin/ai                  ← Cockpit-Launcher (tmux)
├── config/
│   ├── CLAUDE.md           ← globale Regeln für Claude
│   ├── settings.json       ← Claude-Code-Einstellungen
│   ├── tmux.conf           ← tmux-Konfiguration
│   └── agents/             ← eigene Subagents
│       ├── code-reviewer.md
│       ├── researcher.md
│       └── test-writer.md
├── docs/spickzettel.md
└── setup/
    ├── 01-windows.ps1      ← WSL2, Terminal, Schrift
    └── 02-wsl.sh           ← Pakete, Claude Code, Symlinks
```

## Weiterführend

- [Claude Code – Quickstart](https://code.claude.com/docs/en/quickstart)
- [Agent View (Hintergrund-Agenten)](https://code.claude.com/docs/en/agent-view)
- [Worktrees](https://code.claude.com/docs/en/worktrees) · [Subagents](https://code.claude.com/docs/en/sub-agents) · [Agent Teams](https://code.claude.com/docs/en/agent-teams)
