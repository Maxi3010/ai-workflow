# Wie ich mit KI arbeite

> Ein Orchestrator, mehrere Agenten, ein Terminal.
> Mein reproduzierbares Setup für KI-gestützte Softwareentwicklung auf Windows + WSL2 –
> mit **Claude Code** als Orchestrator, **OpenAI Codex** als zweitem Modell und **tmux** als Cockpit.

Ich bin Maximilian, Informatiker mit Schwerpunkt SAP-Entwicklung (ABAP, SAP BTP, S/4HANA Cloud, CAP).
Dieses Repo dokumentiert, **wie** ich mit KI programmiere – und enthält alles, um das Setup auf einem
neuen Rechner in ~15 Minuten wieder aufzubauen.

---

## Die Idee

Ich tippe nicht mehr jede Zeile selbst. Ich arbeite wie ein Tech Lead:

1. **Ein Orchestrator** (Claude Code, stärkstes Modell) versteht die Aufgabe, plant und zerlegt sie.
2. **Mehrere Agenten** arbeiten parallel an unabhängigen Teilen – jeder in seinem eigenen
   git-Worktree, damit sich niemand gegenseitig Dateien überschreibt.
3. **Zwei Modellfamilien**: Claude-Agenten *und* Codex-Agenten. Ein anderes Modell macht andere
   Fehler – deshalb reviewt Codex, was Claude gebaut hat (und umgekehrt).
4. **Ich** entscheide, prüfe Diffs, beantworte Rückfragen und merge.

Der Engpass ist nicht mehr Tippen, sondern **klare Aufträge formulieren und Ergebnisse prüfen**.

```mermaid
flowchart LR
    Ich([Ich]) -->|Ziel, Kontext, Entscheidungen| O[Orchestrator<br/>Claude Code]
    O -->|Plan + Teilaufträge| A1[Claude-Agent 1<br/>worktree agent-1]
    O --> A2[Claude-Agent 2<br/>worktree agent-2]
    O -->|klar abgegrenzte Umsetzung| C1[Codex-Agent<br/>worktree codex-1]
    O -.->|Recherche / Review| S[Subagents<br/>researcher · code-reviewer · test-writer]
    A1 & A2 & C1 -->|Branch + Bericht| R{Review<br/>Claude + Codex}
    R -->|ok| M[(main)]
    R -->|Nacharbeit| O
```

### Warum Claude *und* Codex?

| | Claude Code (Claude Pro) | Codex (ChatGPT Pro) |
|---|---|---|
| **Rolle** | Orchestrator, Architektur, knifflige Teile | Gut abgegrenzte Umsetzung, Zweit-Review |
| **Kontingent** | knapp → sparsam einsetzen | großzügig → Fleißarbeit hierhin |
| **Regeln** | `~/.claude/CLAUDE.md` | `~/.codex/AGENTS.md` – **dieselbe Datei** (Symlink) |
| **Review** | `code-reviewer`-Subagent | `ai review` |

Das verteilt die Last auf zwei Abos und gibt mir bei jedem Merge eine **zweite Meinung von einem
unabhängigen Modell**.

---

## Das Cockpit

Ein Befehl – `ai` – startet im aktuellen Projekt eine tmux-Session mit zwei Fenstern:

```
Fenster 1 · lead                                        Fenster 2 · agents
┌───────────────────────────┬──────────────────┐        ┌──────────────┬──────────────┐
│ ORCHESTRATOR              │ AGENT VIEW       │        │ AGENT 1      │ AGENT 2      │
│ claude                    │ claude agents    │        │ claude       │ claude       │
│                           │ (alle Hinter-    │        │ agent-1      │ agent-2      │
│ hier plane ich und        │  grund-Agenten)  │        ├──────────────┴──────────────┤
│ verteile Aufgaben         ├──────────────────┤        │ CODEX 1                     │
│                           │ SHELL · git      │        │ codex · .worktrees/codex-1  │
└───────────────────────────┴──────────────────┘        └─────────────────────────────┘
```

| Bereich | Was dort läuft | Wofür |
|---|---|---|
| **ORCHESTRATOR** | `claude` | Planen, zerlegen, delegieren, Ergebnisse zusammenführen |
| **AGENT VIEW** | `claude agents` | Status aller Hintergrund-Agenten: arbeitet / braucht mich / fertig |
| **SHELL** | bash | `git`, Tests, `ai review`, schnelle Checks |
| **AGENT 1–N** | `claude --worktree agent-N` | Claude-Worker, jeder auf eigenem Branch |
| **CODEX 1–N** | `codex` in `.worktrees/codex-N` | Codex-Worker auf Branch `codex-N` |

Standard: **2 Claude- + 1 Codex-Worker** (passend zu Claude Pro + ChatGPT Pro).
Anpassen mit `ai -n 3 -c 2` oder dauerhaft über `AI_AGENTS` / `AI_CODEX` in der `~/.bashrc`.

---

## Setup

### Voraussetzungen
- Windows 10/11 (64-bit), Admin-Rechte
- Claude-Abo (ich nutze **Pro**) und ChatGPT-Abo für Codex (ich nutze **Pro**) – Login jeweils im Browser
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
codex              # "Sign in with ChatGPT", dann /quit
```

Das Skript installiert tmux, git, GitHub CLI, ripgrep, fzf, **Claude Code** und **Codex**, und **verlinkt**
die Konfiguration aus diesem Repo nach `~` (Symlinks statt Kopien – so ist jede Änderung an
meinem Setup versioniert).

| Datei im Repo | Ziel | Inhalt |
|---|---|---|
| `config/tmux.conf` | `~/.tmux.conf` | Maus, Alt+Pfeile, Pane-Titel, Statusleiste |
| `config/settings.json` | `~/.claude/settings.json` | Berechtigungen, Agent Teams, tmux-Split-Modus |
| `config/CLAUDE.md` | `~/.claude/CLAUDE.md` **und** `~/.codex/AGENTS.md` | Globale Regeln für beide Tools: Sprache, Rollen, Git-Konventionen |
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

**Beim allerersten Mal in einem Repo:**

```bash
ai init            # legt .worktreeinclude an (.env & Co. wandern in jeden Worktree)
claude             # dem Ordner vertrauen, /exit
ai                 # jetzt können die Worker ihre Worktrees anlegen
```

Worktrees sind frische Checkouts – `node_modules`/venv fehlen dort. Die globalen Regeln sagen den
Agenten deshalb, zuerst Abhängigkeiten zu installieren und Dev-Server auf freien Ports zu starten.

### 1. Planen im Orchestrator

Ich starte mit **Plan-Modus** (`Shift+Tab`), damit erst gedacht und dann gebaut wird:

```text
Ich will eine CSV-Export-Funktion für die Bestellübersicht.
Lies dir zuerst src/orders/ an, dann mach einen Plan, der sich in 3 unabhängige
Teilaufgaben zerlegen lässt (keine zwei Teile fassen dieselbe Datei an).
Für jede Teilaufgabe: Ziel, Dateien, Definition of Done, wie man es testet.
```

### 2. Verteilen – je nach Aufgabe

| Weg | Wann | Wie |
|---|---|---|
| **Subagents** | Kurze, fokussierte Hilfsaufgaben, nur das Ergebnis zählt | Im Orchestrator: *„Lass den researcher klären, wie …“* / *„Lass code-reviewer über den Diff schauen“* |
| **Hintergrund-Agenten** | Unabhängige Aufgaben, die ohne mich laufen können | `ai task "Teilaufgabe 2: …"` oder im AGENT-VIEW-Pane tippen + Enter. Jeder bekommt automatisch einen eigenen Worktree |
| **Claude-Worker-Panes** | Aufgaben, bei denen ich mitreden will | Teilauftrag in AGENT 1–2 einfügen (`Alt+2` wechselt ins Fenster) |
| **Codex-Worker** | Klar abgegrenzte Umsetzung, viel Fleißarbeit | Orchestrator schreibt einen **eigenständigen** Auftrag, ich füge ihn in CODEX 1 ein |
| **Agent Teams** *(experimentell)* | Agenten sollen sich gegenseitig abstimmen | *„Spawn 3 teammates: …“* – in tmux bekommt jeder automatisch ein eigenes Pane. Token-hungrig! |

Ein Prompt für den Orchestrator, der beide Modelle nutzt:

```text
Plane das Feature in Teilaufgaben. Teil 1 und 2 schicke als Hintergrund-Agenten los.
Für Teil 3 schreib mir einen vollständigen, eigenständigen Auftrag für Codex
(Ziel, Dateien, Definition of Done, Testbefehl) – den gebe ich an CODEX 1 weiter.
```

### 3. Überwachen

- **AGENT VIEW** zeigt, wer arbeitet, wer eine Frage hat (gelb) und wer fertig ist (grün).
  `Space` = reinschauen und antworten, `Enter` = voll übernehmen, `←` = zurück.
- **Berechtigungsfragen** lassen sich nicht im Peek-Panel beantworten – dafür mit `→` in die
  Session wechseln. Wer weniger Rückfragen will, erlaubt sichere Befehle in `settings.json`.
- Hintergrund-Agenten laufen weiter, auch wenn ich tmux oder das Terminal schließe – ein Neustart
  von Windows/WSL beendet sie aber (danach in der Agent View wieder fortsetzen).
- Panes, in denen ein Agent auf mich wartet, klingeln – tmux markiert das Fenster in der Leiste.

### 4. Prüfen und zusammenführen – mit zwei Modellen

```text
Lass code-reviewer die Branches worktree-agent-1, worktree-agent-2 und codex-1 gegen main prüfen.
Fass danach zusammen, was gemerged werden kann und was nachgebessert werden muss.
```

Und die Gegenprobe vom anderen Modell, im SHELL-Pane auf dem jeweiligen Branch:

```bash
ai review          # Codex prüft den aktuellen Branch gegen main, ändert nichts
```

Agenten committen auf ihren eigenen Branches und öffnen bei Bedarf Draft-PRs. **Gemerged wird
nur von mir.** Aufräumen: `ai clean`.

---

## Spickzettel

| Befehl | Wirkung |
|---|---|
| `ai` | Cockpit im aktuellen Repo (3 Worker) |
| `ai -n 3 -c 2` / `ai ~/projekte/x` | Andere Anzahl Claude-/Codex-Worker / anderes Verzeichnis |
| `ai task "…"` | Claude-Hintergrund-Agent losschicken |
| `ai review [branch]` | Codex prüft den aktuellen Branch (Zweitmeinung) |
| `ai list` | Agent View im Vollbild |
| `ai init` | Projekt vorbereiten (`.worktreeinclude`) |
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

1. **Ein Agent, ein Auftrag, eigene Dateien.** Arbeit nach Dateien schneiden, nicht nach
   Feature-Namen – zwei Agenten im selben Modul knallen spätestens beim Merge.
2. **Definition of Done mitgeben.** „Fertig, wenn `npm test` grün ist und der Endpoint 200 liefert.“
3. **Erst planen, dann bauen.** Plan-Modus spart mehr Zeit, als er kostet.
4. **Verifizieren lassen.** Jeder Auftrag endet mit Tests/Linter – nicht mit „sollte passen“.
5. **Zwei Modelle, zwei Meinungen.** Was Claude baut, prüft Codex – und umgekehrt.
6. **Ich bleibe Reviewer.** KI schreibt, ich entscheide. Kein Merge ohne gelesenen Diff.
7. **Lieber 3 gute als 8 halbe Agenten.** Ab 4–5 parallelen Sessions wird mein Review zum Engpass.
8. **Frisch starten statt zerfasern.** Wiederholt sich ein Agent: Zusammenfassung holen, `/clear`,
   mit der Zusammenfassung neu beginnen. Dauerhaftes Wissen gehört in `CLAUDE.md`/`AGENTS.md`.
9. **Oft committen.** Jeder Commit ist ein Checkpoint; Uncommittetes geht beim Worktree-Aufräumen verloren.

### Welches Werkzeug wann?

| Situation | Werkzeug |
|---|---|
| Kurze Frage oder Prüfung mitten in der Arbeit | Subagent (`researcher`, `code-reviewer`) |
| Unabhängige Aufgabe, ich muss nicht zuschauen | Hintergrund-Agent (`ai task`, Agent View) |
| Aufgabe, bei der ich mitreden will | Worker-Pane (Claude oder Codex) |
| Viel Fleißarbeit, Claude-Kontingent schonen | Codex-Worker |
| Zweitmeinung vor dem Merge | `ai review` (Codex) + `code-reviewer` (Claude) |
| Muss laufen, auch wenn der Laptop aus ist | Scheduled Task / Routine in der Cloud (claude.ai/code) |
| In Skripten oder CI | `claude -p "…"` bzw. `codex exec "…"` |

### Kontingent (Claude Pro + ChatGPT Pro)

Jeder Agent verbraucht eigenes Kontingent. Mein Standard: **Orchestrator + 2 Claude-Worker +
1 Codex-Worker**. Claude-Subagents laufen auf Sonnet (in `config/agents/*.md` festgelegt), Opus
bleibt dem Orchestrator. Fleißarbeit wandert zu Codex, weil ChatGPT Pro dort mehr Luft hat.
Agent Teams sind token-hungrig – nur gezielt für Reviews und Recherche.

---

## Repo-Struktur

```
ai-workflow/
├── README.md               ← diese Doku
├── bin/ai                  ← Cockpit-Launcher (tmux)
├── config/
│   ├── CLAUDE.md           ← globale Regeln (Claude + Codex)
│   ├── settings.json       ← Claude-Code-Einstellungen
│   ├── tmux.conf           ← tmux-Konfiguration
│   ├── worktreeinclude.example ← Vorlage für .worktreeinclude
│   └── agents/             ← eigene Subagents
│       ├── code-reviewer.md
│       ├── researcher.md
│       └── test-writer.md
├── docs/spickzettel.md
└── setup/
    ├── 01-windows.ps1      ← WSL2, Terminal, Schrift
    └── 02-wsl.sh           ← Pakete, Claude Code, Codex, Symlinks
```

## Weiterführend

- [Claude Code – Quickstart](https://code.claude.com/docs/en/quickstart)
- [Agent View (Hintergrund-Agenten)](https://code.claude.com/docs/en/agent-view)
- [Worktrees](https://code.claude.com/docs/en/worktrees) · [Subagents](https://code.claude.com/docs/en/sub-agents) · [Agent Teams](https://code.claude.com/docs/en/agent-teams)
- [Codex CLI](https://github.com/openai/codex)

## Was ich aus der Community übernommen habe (Stand Dezember 2026)

- **3–5 parallele Agenten sind die praktische Grenze**, danach wird das Review zum Engpass;
  zum Einstieg 2–3 ([opencomputer.dev](https://opencomputer.dev/blog/claude-code-parallel-agents-worktrees/),
  [MindStudio – Operator Pattern](https://www.mindstudio.ai/blog/claude-code-operator-pattern-parallel-terminals)).
- **`.worktreeinclude`** für `.env` & Co. und Abhängigkeiten pro Worktree neu installieren
  ([opencomputer.dev](https://opencomputer.dev/blog/claude-code-parallel-agents-worktrees/)).
- **`worktree.baseRef: "head"`**, damit Worker auf meinem aktuellen Feature-Branch aufbauen statt auf `main`
  ([frr.dev – Worktree-Tricks](https://www.frr.dev/posts/claude-code-worktrees-parallel-agents-tips/)).
- **`isolation: worktree`** im Subagent-Frontmatter für Agenten, die Dateien ändern (mein `test-writer`)
  ([frr.dev](https://www.frr.dev/posts/claude-code-worktrees-parallel-agents-tips/)).
- **Agent View: Berechtigungen nur nach Wechsel in die Session beantwortbar**; Sessions überleben
  keinen Neustart ([Herdbell](https://herdbell.com/blog/claude-code-agent-view)).
- **Hintergrund-Werkzeuge nach Zweck wählen**: Agent View, `-p`, `/loop`, Routines
  ([wmedia.es](https://wmedia.es/en/tips/claude-code-background-agents-map)).
- **Claude und Codex kombinieren**: Codex-Worker in eigenen Worktrees, Claude als Reviewer
  ([DEV Community](https://dev.to/bokuwalily/swarming-claude-code-and-codex-in-parallel-running-multiple-agents-at-once-with-tmux-and-git-1fej)).
