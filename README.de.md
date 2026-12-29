# Wie ich mit KI arbeite

[English](README.md) · **Deutsch**

Mein Setup für Softwareentwicklung mit KI-Agenten auf Windows mit WSL2. Dot koordiniert die Arbeit, Claude Code setzt sie in getrennten Worktrees um, und Codex prüft die Änderungen unabhängig, bevor ich über das Mergen entscheide.

Ich bin Maximilian und entwickle hauptsächlich im SAP-Umfeld (ABAP, SAP BTP, S/4HANA Cloud, CAP). Mit diesem Repo baue ich das Setup auf einem neuen Rechner in etwa 15 Minuten wieder auf.

## Wie es funktioniert

Dot ist mein primärer Orchestrator. Ich beschreibe Ziel und Rahmenbedingungen; Dot plant, grenzt unabhängige Aufgaben ab und übergibt die Umsetzung an Claude Code. Jeder Worker erhält einen eigenen Git-Worktree und Branch, damit weder andere Worker noch mein Haupt-Checkout überschrieben werden. Ich lasse höchstens zwei Claude-Worker gleichzeitig arbeiten.

Codex prüft die Umsetzung, Tests und den konkreten Commit unabhängig. Der Builder behebt Blocker, testet erneut und lässt den neuen Commit noch einmal prüfen. Dot fasst überprüfte Ergebnisse und verbleibende Risiken zusammen. Ich lese den Diff und entscheide ausdrücklich, ob gemergt wird. Ein Draft-PR, grüne Tests oder ein positives Review lösen keinen automatischen Merge aus.

```mermaid
flowchart LR
    Ich([Maximilian]) -->|Ziel, Kontext, Entscheidungen| D[Dot-Orchestrator]
    D -->|unabhängiger Auftrag| A1[Claude-Worker 1<br/>eigener Worktree]
    D -->|unabhängiger Auftrag| A2[Claude-Worker 2<br/>eigener Worktree]
    A1 & A2 -->|getesteter Commit| CX[Unabhängiges Codex-Review]
    CX -->|Blocker| A1 & A2
    CX -->|Review-Ergebnis| D
    D --> R{Maximilian liest Diff<br/>ausdrückliche Merge-Entscheidung}
    R -->|freigegeben| M[(main)]
    R -->|Nacharbeit| D
```

Das ist mein einziger empfohlener Ablauf. Die `ai`-CLI und das tmux-Cockpit sind Ausführungswerkzeuge für seine ausdrücklichen Übergaben. Sie verteilen keine Dot-Aufträge automatisch und erzwingen keine Modellauswahl. Der vorhandene eigenständige Claude-Orchestrator bleibt nur verfügbar, falls Dot nicht erreichbar ist.

### Rollen und Modellauswahl

| Rolle | Aufgabe |
|---|---|
| Dot | Planen, Aufgaben abgrenzen, Übergaben koordinieren, Blocker und überprüfte Ergebnisse verfolgen |
| Claude Code (Claude-Abo) | In getrennten Worktrees umsetzen und testen; höchstens zwei Worker gleichzeitig |
| Codex (ChatGPT-Abo) | Unabhängiges, lesendes Review des Diffs und getesteten Commits |
| Maximilian | Diff lesen und Merge ausdrücklich freigeben oder ablehnen |

Für die Umsetzung wähle ich das kleinste verfügbare Claude-Modell, das zur Aufgabe passt: **Haiku** für kleine, klar begrenzte Änderungen, **Sonnet** für normale Entwicklung, **Opus** für schwierige Architekturentscheidungen. Die Auswahl erfolgt manuell anhand der im Abo verfügbaren Modelle; die CLI wählt sie nicht automatisch. Ich nutze die vorhandenen, über Abos laufenden Clients und füge keine kostenpflichtigen API-Aufrufe hinzu. Die vorhandene Claude-Agent-Konfiguration und CLI-Standards bleiben unverändert.

Die vorhandenen CLI-Review-Regeln unterstützen den Ablauf: Der Builder kann `ai review` aufrufen, Blocker beheben und den exakt geänderten Commit erneut prüfen lassen, bis Codex `Urteil: MERGEN` schreibt oder nach zwei Runden an mich eskaliert wird. Das Urteil ist eine Empfehlung, keine Merge-Freigabe. Nutze ich ausdrücklich `ai -c 1` für einen Codex-Worker zur Umsetzung, trenne ich dessen Arbeit vom unabhängigen Review.

### Gemeinsames Wissen und Beobachtung

MCP ist eine gemeinsame, eingeschränkte Wissensschnittstelle für Agenten, sofern eingerichtet. Ich gebe nur erlaubte lokale Ressourcen frei und veröffentliche keine privaten Dokumente, Zugangsdaten oder Rohprotokolle in Git. MCP verteilt keine Aufgaben.

[AgentControlCenter](https://github.com/Maxi3010/AgentControlCenter) ist ein separates, lokal ausgerichtetes Beobachtungsprojekt. Es zeigt ausdrückliche Workflow-Ereignisse und freiwillig freigegebene, redigierte lokale Telemetrie; es gibt nicht vor, nicht zugängliche Cloud-Interna auszulesen oder Agenten automatisch zu starten. Hermes ist optional und standardmäßig nicht verbunden.

## Das Cockpit

`ai` startet im aktuellen Projekt eine tmux-Session mit zwei Fenstern:

```
Fenster 1 · lead                                        Fenster 2 · agents
┌───────────────────────────┬──────────────────┐        ┌──────────────┬──────────────┐
│ ORCHESTRATOR              │ AGENT VIEW       │        │ AGENT 1      │ AGENT 2      │
│ claude                    │ claude agents    │        │ claude       │ claude       │
│                           │ (alle Hinter-    │        │ agent-1      │ agent-2      │
│ Dot-Auftrag umsetzen      │  grund-Agenten)  │        │              │              │
│ lokale Arbeit verfolgen   ├────────┬─────────┤        │              │              │
│                           │ SHELL  │ CODEX   │        │              │              │
│                           │ git    │ REVIEWER│        │              │              │
└───────────────────────────┴────────┴─────────┘        └──────────────┴──────────────┘
```

| Pane | Läuft dort | Wofür |
|---|---|---|
| ORCHESTRATOR (bisheriger Pane-Name) | `claude` | abgegrenzte Ausführung und lokale Koordination unter Dot |
| AGENT VIEW | `claude agents` | Überblick über die Hintergrund-Agenten: arbeitet, wartet auf mich, fertig |
| SHELL | bash | `git`, Tests, `ai review` |
| AGENT 1–N | `claude --worktree agent-N` | Claude-Worker, jeder auf eigenem Branch |
| CODEX REVIEWER | `codex` | Reviews per `/review` gegen einen Branch, einen Commit oder offene Änderungen |

Standardmäßig sind es zwei Claude-Worker; dabei bleibt es auch in meinem von Dot koordinierten Ablauf. Die CLI unterstützt weiterhin größere Konfigurationen (etwa `ai -n 3`), die ich in diesem Ablauf nicht verwende; dauerhaft geht das über `AI_AGENTS` in der `~/.bashrc` bzw. `~/.zshrc`. `ai -c 1` startet zusätzlich einen Codex-Worker in `.worktrees/codex-1`.

### Das Pixel-Büro

Die Agent View ist praktisch, aber nüchtern. Mit `ai office` sehe ich meine Agenten zusätzlich als Figuren in einem Pixel-Büro im Browser. Wer arbeitet, sitzt am Schreibtisch und tippt. Wer sucht, liest. Wer auf mich wartet, hält ein Schild hoch. Fertige Agenten laufen in der Lounge herum, Subagents bekommen eigene Figuren.

Dahinter steckt [Pixel Agents](https://github.com/pablodelucca/pixel-agents). `ai office` startet es als eigenes Fenster `office` im Cockpit, mit fester Version und mit `--no-terminal`: Das Büro schaut nur zu und kann selbst keine Agenten starten. Den Link mit `?token=…` öffne ich im Windows-Browser, das klappt dank mirrored networking direkt.

Beim ersten Start fragt das Büro im Browser, ob es Hooks in `~/.claude/settings.json` eintragen darf. Erst danach ändert es etwas, vorher legt es ein Backup an, und alles bleibt auf `127.0.0.1`. Die angebotenen Verbrauchsbalken habe ich übersprungen, für die Figuren braucht man sie nicht. Abschalten lässt sich alles in den Einstellungen des Büros.

Eine Falle aus dem ersten Versuch: Ohne Node.js in Ubuntu nimmt WSL das `npx` aus Windows. Dann läuft das Büro unter Windows, die Hooks landen in den Windows-Einstellungen von Claude und das Büro sieht die Agenten aus WSL nie. Das Setup installiert deshalb Node.js 22 in Ubuntu, und `ai office` bricht ab, wenn es nur das Windows-`npx` findet.

Codex taucht im Büro noch nicht auf, Pixel Agents kennt bisher nur Claude Code. Wie der Codex-Reviewer eine eigene Figur bekommen könnte, steht in [ideas/office-mode.md](ideas/office-mode.md).

## Setup

Was man braucht: Windows 10 oder 11 (64 Bit) mit Admin-Rechten, ein Claude-Abo, ein ChatGPT-Abo und einen GitHub-Account.

### Schritt 1: Windows

In einer PowerShell als Administrator:

```powershell
mkdir $HOME\Projects -Force; cd $HOME\Projects
git clone https://github.com/Maxi3010/ai-workflow.git
cd ai-workflow
Set-ExecutionPolicy -Scope Process Bypass -Force
.\setup\01-windows.ps1
```

Das Skript installiert WSL2 mit Ubuntu, Windows Terminal und eine Programmierschrift. Außerdem legt es eine `.wslconfig` an (8 GB RAM, mirrored networking). Danach den Rechner neu starten.

### Schritt 2: Ubuntu

Ubuntu aus dem Startmenü öffnen, Benutzer anlegen, dann:

```bash
git clone https://github.com/Maxi3010/ai-workflow.git ~/projects/ai-workflow
bash ~/projects/ai-workflow/setup/02-wsl.sh
exec $SHELL         # neue Shell (bash oder zsh), damit PATH stimmt
gh auth login      # GitHub verbinden
claude             # einmal einloggen, dann /exit
codex              # "Sign in with ChatGPT", dann /quit
```

Beim ersten `claude` und `codex` öffnet sich der Browser zum Einloggen. Unter WSL kann der Link dabei abgeschnitten werden, dann meldet die Seite „Fehlender client_id Parameter“. Das Setup installiert deshalb `wslu` und setzt `BROWSER=wslview`. Klappt es trotzdem nicht, den vollständigen Link aus dem Terminal kopieren und selbst im Browser öffnen.

Das Skript installiert tmux, git, die GitHub CLI, ripgrep, fzf, Node.js 22, Claude Code und Codex. Die Konfiguration verlinkt es aus diesem Repo nach `~`, statt sie zu kopieren. Änderungen am Setup landen dadurch automatisch in git.

| Datei im Repo | Ziel | Inhalt |
|---|---|---|
| `config/tmux.conf` | `~/.tmux.conf` | Maus, Alt+Pfeile, Pane-Titel, Statusleiste |
| `config/settings.json` | `~/.claude/settings.json` (Kopie, siehe unten) | Berechtigungen, Agent Teams, keine KI-Attribution |
| `config/CLAUDE.md` | `~/.claude/CLAUDE.md` und `~/.codex/AGENTS.md` | Regeln für beide Tools: Sprache, Rollen, Git, Schreibstil |
| `config/agents/*.md` | `~/.claude/agents/` | eigene Subagents |
| `bin/ai` | `~/.local/bin/ai` | das Cockpit |

`settings.json` ist die Ausnahme: Claude Code schreibt selbst in diese Datei, zum Beispiel das Farbschema, und schreibt sie dabei komplett neu. Mit einem Link landete das im Repo, und `git pull` blieb hängen. Deshalb kopiert `scripts/claude-settings.sh apply` die Regeln aus dem Repo hinein und lässt eigene Einträge von Claude Code stehen. `ai doctor` meldet, wenn eine Regel fehlt, und `scripts/claude-settings.sh apply` stellt sie wieder her. Vor jeder Änderung gibt es ein Backup.

Ordnernamen halte ich auf Englisch: `~/projects` in WSL, `C:\Users\<ich>\Projects` unter Windows. Repos, an denen Agenten arbeiten, klone ich nach `~/projects` in WSL, weil das Linux-Dateisystem dort deutlich schneller ist als `/mnt/c/...`. An die Windows-Projekte komme ich über den Link `~/win-projects`, den das Setup anlegt. VS Code öffnet WSL-Projekte mit `code .` direkt aus Ubuntu.

## Ein Arbeitstag

```bash
cd ~/projects/my-repo
ai                 # Cockpit starten oder wieder anhängen
```

Beim ersten Mal in einem Repo:

```bash
ai init            # legt .worktreeinclude an, damit .env & Co. in jeden Worktree kopiert werden
claude             # dem Ordner vertrauen, /exit
ai                 # jetzt können die Worker ihre Worktrees anlegen
```

Ein Worktree ist ein frischer Checkout, `node_modules` und venvs fehlen dort. Deshalb steht in den Regeln, dass Agenten zuerst die Abhängigkeiten installieren und Dev-Server auf einem freien Port starten.

### Planen

Ich beschreibe Dot zuerst Ziel und Rahmenbedingungen. Die Worker können für ihren abgegrenzten Auftrag den Claude-Plan-Modus (`Shift+Tab`) nutzen, bevor sie Code ändern:

```text
Ich will eine CSV-Export-Funktion für die Bestellübersicht.
Lies dir zuerst src/orders/ an, dann mach einen Plan, der sich in höchstens 2 unabhängige
Teilaufgaben zerlegen lässt (keine zwei Teile fassen dieselbe Datei an).
Für jede Teilaufgabe: Ziel, Dateien, Definition of Done, wie man es testet.
```

### Verteilen

| Weg | Wann | Wie |
|---|---|---|
| Subagents | kurze Hilfsaufgaben, nur das Ergebnis zählt | in der abgegrenzten Claude-Session: „Lass den researcher klären, wie …“ |
| Hintergrund-Agenten | Aufgaben, die ohne mich laufen können | `ai task "Teilaufgabe 2: …"` oder im AGENT-VIEW-Pane eintippen. Jeder bekommt automatisch einen Worktree. |
| Worker-Panes | Aufgaben, bei denen ich mitreden will | Auftrag in AGENT 1 oder 2 einfügen, `Alt+2` wechselt ins Fenster |
| Agent Teams (experimentell) | Agenten sollen sich untereinander abstimmen | „Coordinate up to 2 teammates: …“. In tmux bekommt jeder ein eigenes Pane. Verbraucht viele Tokens. |

Ein Start-Prompt für Dot:

```text
Plane das Feature in höchstens 2 unabhängige Teilaufgaben und übergib sie ausdrücklich an Claude-Worker in eigenen Worktrees.
Verlange Tests und ein unabhängiges Codex-Review (ai review) jedes konkreten Commits vor dem Fertigmelden.
```

### Zuschauen

In der AGENT VIEW sehe ich, wer arbeitet, wer eine Frage hat (gelb) und wer fertig ist (grün). Mit `Space` schaue ich kurz rein und kann antworten, mit `Enter` übernehme ich die Session, mit `←` geht es zurück. Berechtigungsfragen lassen sich nur in der Session selbst beantworten, also mit `→` hineinwechseln. Damit es weniger davon gibt, erlaube ich sichere Befehle in `settings.json`.

Hintergrund-Agenten laufen weiter, wenn ich tmux oder das Terminal schließe. Ein Neustart von Windows beendet sie allerdings, danach setze ich sie in der Agent View fort. Wartet ein Agent auf mich, markiert tmux sein Fenster in der Statusleiste.

### Prüfen

```mermaid
sequenceDiagram
    participant C as Claude-Agent
    participant X as Codex (Reviewer)
    participant O as Dot
    participant M as Ich
    C->>C: implementieren, testen, committen
    C->>X: ai review
    X-->>C: Blocker / Sollte / Kann + Urteil
    C->>C: Blocker beheben (max. 2 Runden)
    C->>O: Bericht inkl. Codex-Urteil
    O->>M: code-reviewer + Codex-Review zusammengefasst
    M->>M: Diff lesen, mergen
```

Dot koordiniert ausdrückliche Review-Übergaben mithilfe der vorhandenen CLI-Regeln und Befehle. Nachprüfen kann ich jederzeit:

```bash
ai review                    # Codex prüft den aktuellen Branch
ai review worktree-agent-1   # einen bestimmten Agenten-Branch
ai review --all              # alle Agenten-Branches nacheinander
```

Jedes Review landet in `.git/ai-reviews/<branch>.md`. Zum Schluss frage ich den Orchestrator:

```text
Lass code-reviewer alle Agenten-Branches prüfen und gleiche das mit den Codex-Reviews in
.git/ai-reviews/ ab. Wo sind sich beide Modelle einig, wo widersprechen sie sich?
Was kann ich mergen?
```

Für schnelle Rückfragen zwischendurch nehme ich das Pane CODEX REVIEWER mit `/review`. Die Agenten committen auf ihre eigenen Branches und öffnen bei Bedarf Draft-PRs. Mergen tue nur ich. Aufräumen: `ai clean`.

## Weiterarbeiten, wenn der Laptop schläft

Lokale Agenten laufen in WSL auf meinem Laptop. Geht der in den Standby, frieren sie ein. Sie machen nach dem Aufwachen weiter, aber in der Zwischenzeit passiert nichts. Für Arbeit, die weiterlaufen soll, wenn ich weg bin, gibt es zwei Wege.

Der erste ist die Cloud. `ai cloud "Auftrag"` startet einen Claude-Agenten auf den Servern von Anthropic, das geht auch mit Pro. Er klont das Repo von GitHub, arbeitet auf einem eigenen Branch, pusht und öffnet einen Draft-PR. Verfolgen kann ich ihn auf claude.ai/code oder in der Claude-App am Handy, und `claude --teleport` holt die Session zurück ins Terminal. Mit `ai cloud --codex "Auftrag"` läuft dasselbe bei OpenAI. Dafür lege ich einmal auf chatgpt.com/codex eine Cloud-Umgebung an und trage ihre ID als `AI_CODEX_ENV` in die `~/.bashrc` bzw. `~/.zshrc` ein. Das Ergebnis hole ich mit `codex apply <TASK_ID>`.

Die Cloud sieht nur, was auf GitHub liegt. `ai cloud` warnt deshalb, wenn es uncommittete Änderungen oder ungepushte Commits gibt. Cloud-Agenten verbrauchen dasselbe Kontingent wie lokale.

Der zweite Weg ist, den Laptop wach zu halten. `ai awake` verhindert den Standby, solange der Befehl läuft, und ändert keine Einstellungen dauerhaft. Zuklappen schickt Windows trotzdem in den Standby. Wer am Netzteil zuklappen und weiterarbeiten will, stellt „Beim Zuklappen: Nichts unternehmen“ ein. Das Windows-Setup fragt danach und ändert die Einstellung nur für den Netzbetrieb.

Dot koordiniert ausdrückliche Cloud-Übergaben, wenn Arbeit während meiner Abwesenheit weiterlaufen soll; `ai cloud` ist das Ausführungswerkzeug. Wenn ich zurück bin, lasse ich die Branches wie gewohnt mit `ai review` von Codex prüfen.

| Lage | Was ich nehme |
|---|---|
| Laptop bleibt offen und am Strom | lokale Agenten, optional `ai awake` |
| Laptop am Netzteil zugeklappt | lokale Agenten mit der Zuklapp-Einstellung |
| Laptop im Rucksack oder aus | `ai cloud` |
| jede Nacht dasselbe, zum Beispiel ein Review | `/schedule` in Claude Code, das läuft als geplante Aufgabe in der Cloud |

## Tests

Was ich den Agenten sonst immer wieder sagen müsste, prüfen Tests. Bricht jemand eine Abmachung, egal ob ich, Claude oder Codex, wird ein Test rot. Auf GitHub laufen sie bei jedem Push.

```bash
make test               # alles (gut 150 Tests)
make test-unit          # Funktionen von bin/ai und die Wasserzeichen-Prüfung einzeln
make test-integration   # echtes tmux-Cockpit und Setup-Skript in einer Sandbox
make test-checks        # Einzelprüfungen: Regeln, Konfiguration, Doku, Dateiformate, Lint
```

| Ebene | Was geprüft wird | Beispiele |
|---|---|---|
| Unit (`tests/unit/`) | jede Funktion für sich, ohne tmux | Session-Namen, Argumentprüfung, Worktrees, `ai review`, Erkennung von Wasserzeichen |
| Integration (`tests/integration/`) | das Zusammenspiel | Cockpit-Layout in tmux, Start der Worker, Verhalten ohne Ordner-Vertrauen, Setup mit Backups, zweiter Setup-Lauf, Skills |
| Einzelprüfungen (`tests/checks/`) | feste Regeln und Konsistenz | keine Wasserzeichen in der Historie, neuester Stand, Codex-Review, englische Ordnernamen, README passt zum Code |

Ob die echte Installation stimmt, prüft `ai doctor`: Programme, Logins, Links, Skills, Git-Einstellungen und ob ai-workflow auf dem neuesten Stand ist. Den ganzen Ablauf mit echten Agenten spiele ich mit `ai playground` und [docs/praxistest.md](docs/praxistest.md) durch.

Die Tests laufen in einer Sandbox mit eigenem `$HOME` und eigenem tmux-Server. `claude`, `codex`, `apt-get`, `curl` und `sudo` sind Attrappen, die ihre Aufrufe nur protokollieren. Installiert wird nichts, Kontingent wird keins verbraucht.

### Regeln, die automatisch durchgesetzt werden

| Regel | Womit |
|---|---|
| Keine KI-Wasserzeichen in Commits (`Co-Authored-By: Claude`, `Claude-Session`, „Generated with …“) | `attribution` in `settings.json`, Regel in `CLAUDE.md`, commit-msg-Hook in `.githooks/`, Test über die ganze Historie |
| Autor und Committer bin ich, nie eine KI-Identität (sonst listet GitHub die KI als Contributor) | pre-commit-Hook in `.githooks/`, Prüfung von Autor und Committer über die ganze Historie |
| Immer auf dem neuesten Stand arbeiten | Regel in `CLAUDE.md`, `pull.rebase` und `fetch.prune` im Setup, Test |
| Codex-Review vor der Fertigmeldung erforderlich | Regel in `CLAUDE.md`, `ai review` ist ohne Rückfrage erlaubt; Tests prüfen die Konfiguration, nicht ob ein echtes Review stattgefunden hat |
| Nichts löschen ohne meine Erlaubnis | `permissions.ask` in `settings.json` für rm, git clean, reset --hard, Branch-Löschen, Rebase und Ähnliches; Regel in `CLAUDE.md`; Test, dass keine allow-Regel das aushebelt und kein Agent ohne Rückfragen startet |
| Englische Ordnernamen (`projects`) | Test über Doku und Skripte |

Claude Code startet seit Version 2.1.283 im Auto-Modus und beantwortet die meisten Rückfragen selbst. Die `ask`-Regeln gelten trotzdem: Löschen und Co. fragt immer mich, und `deny`-Regeln blockieren in jedem Modus ([Permission modes](https://code.claude.com/docs/en/permission-modes)). Wer bei jeder Dateiänderung gefragt werden will, setzt `"defaultMode": "default"` unter `permissions`.

Agenten dürfen außerdem keine Zugangsdaten lesen: `.env`, `~/.ssh`, `~/.aws`, das GitHub-Token in `~/.config/gh` und die Logins von Claude und Codex stehen auf `deny`.

Die Löschregel hat eine Grenze: Claude Code prüft den Befehlstext. Löscht ein Agent über einen Umweg, etwa ein Python-Skript, greift die Rückfrage nicht. Dafür steht die Regel zusätzlich in `CLAUDE.md`, und die Agenten arbeiten in eigenen Worktrees, sodass dein Hauptordner unberührt bleibt.

Für die Wasserzeichen reicht die Einstellung allein nicht, Claude hält sich laut einigen Berichten nicht immer daran. Der Hook lehnt solche Commits deshalb einfach ab. Nach `setup/02-wsl.sh` ist er aktiv, sonst mit `make hooks`.

## Spickzettel

| Befehl | Wirkung |
|---|---|
| `ai` | Cockpit im aktuellen Repo (2 Worker) |
| `ai -n 3` / `ai -c 1` / `ai ~/projects/x` | mehr Claude-Worker / zusätzlich ein Codex-Worker / anderes Verzeichnis |
| `ai task "…"` | Claude-Hintergrund-Agent losschicken |
| `ai cloud "…"` / `ai cloud --codex "…"` | Agent in der Cloud, läuft weiter, wenn der Laptop schläft |
| `ai awake` | Windows wach halten, solange lokale Agenten arbeiten |
| `ai review [branch]` / `ai review --all` | Codex prüft einen oder alle Agenten-Branches, Ergebnis in `.git/ai-reviews/` |
| `ai list` | Agent View im Vollbild |
| `ai office` | Pixel-Büro: Agenten als Figuren im Browser |
| `ai init` | Projekt vorbereiten (`.worktreeinclude`) |
| `ai doctor` | prüfen, ob die Installation vollständig ist |
| `ai playground` | Übungsprojekt für den Praxistest anlegen |
| `ai stop` | Cockpit schließen, Hintergrund-Agenten laufen weiter |
| `ai clean` | verwaiste Worktrees aufräumen |
| `ai help` | alle Befehle anzeigen |

| Taste | Wirkung |
|---|---|
| `Alt+←↑→↓` | Pane wechseln |
| `Alt+1` / `Alt+2` | Fenster lead / agents |
| `Alt+z` | Pane maximieren und zurück |
| `Ctrl+b`, dann `S` | in alle Panes gleichzeitig tippen |
| `Ctrl+b`, dann `d` | Cockpit verlassen, alles läuft weiter |
| `Shift+Tab` (in Claude) | Modus wechseln: Manual, Auto-Edit, Plan |
| `Esc` (in Claude) | Agent unterbrechen und umlenken |

Mehr in [docs/spickzettel.md](docs/spickzettel.md). Für den ersten echten Durchlauf gibt es [docs/praxistest.md](docs/praxistest.md).

## Was der Praxistest gezeigt hat

Den ganzen Ablauf habe ich im Dezember 2026 mit `ai playground` durchgespielt: zwei Claude-Agenten, je eine Funktion, Codex als Reviewer.

- Codex hat in drei Runden drei echte Unicode-Fehler gefunden, die Claude übersehen hatte: zerlegte Umlaute (NFD), kombinierende Zeichen, die Wörter auseinanderreißen („İstanbul“ wurde zu „i“ und „stanbul“), und Hindi-Wörter mit Vokalzeichen. Das Vier-Augen-Prinzip mit einem zweiten Modell lohnt sich.
- Ein Agent meldete „MERGEN im zweiten Durchgang“, im Codex-Protokoll stand aber nur die erste Runde. Seitdem nennt jedes Review in der ersten Zeile den geprüften Commit, und ein MERGEN zählt nur für genau diesen.
- `codex exec` hing 17 Minuten, weil es ohne Terminal auf die Standardeingabe wartete. `ai review` gibt Codex jetzt `/dev/null` als Eingabe und bricht nach 15 Minuten ab. Der Exit-Code sagt eindeutig: 0 = MERGEN, 2 = NACHARBEIT, 1 = kein gültiges Review.
- Die Merge-Reihenfolge zählt. Codex prüft jeden Branch mit allen Tests. Fehlt auf dem Branch die Arbeit des anderen Agenten, sind die Tests rot und das Urteil heißt NACHARBEIT, obwohl der Branch selbst in Ordnung ist. Lösung: erst den einen Branch mergen, den anderen darauf rebasen und neu prüfen.
- Das Kontingent ist geteilt. Codex lief beim Test zeitgleich mit Arbeit an meiner Website und war danach bei 8 % des 5-Stunden-Fensters. Wie viel eine Runde allein kostet, messe ich noch.
- In meiner zsh ist `grep` ein Alias für `ripgrep`. Für Befehle, die ich weitergebe, nehme ich deshalb `command grep`.

## Was sich bewährt hat

1. Ein Agent, ein Auftrag, eigene Dateien. Ich teile die Arbeit nach Dateien auf, nicht nach Feature-Namen. Zwei Agenten im selben Modul geben spätestens beim Merge Konflikte.
2. Jeder Auftrag hat eine Definition of Done, zum Beispiel: fertig, wenn `npm test` grün ist und der Endpoint 200 liefert.
3. Erst planen, dann bauen. Der Plan-Modus spart mehr Zeit, als er kostet.
4. Jeder Auftrag endet mit Tests oder Linter. „Sollte passen“ zählt nicht.
5. Was Claude baut, prüft Codex, bevor es als fertig gilt.
6. Ich merge nichts, dessen Diff ich nicht gelesen habe.
7. Im Dot-Ablauf arbeiten höchstens zwei Claude-Worker gleichzeitig, damit die Reviews überschaubar bleiben.
8. Wenn sich ein Agent wiederholt, lasse ich ihn zusammenfassen, mache `/clear` und starte mit der Zusammenfassung neu. Was dauerhaft gelten soll, kommt in `CLAUDE.md` bzw. `AGENTS.md`.
9. Oft committen. Ein Commit ist ein Checkpoint, und Uncommittetes ist weg, wenn ein Worktree aufgeräumt wird.

### Welches Werkzeug wann

| Situation | Werkzeug |
|---|---|
| kurze Frage oder Prüfung mitten in der Arbeit | Subagent (`researcher`, `code-reviewer`) |
| unabhängige Aufgabe, ich muss nicht zuschauen | Hintergrund-Agent (`ai task`, Agent View) |
| Aufgabe, bei der ich mitreden will | Worker-Pane |
| Zweitmeinung vor dem Merge | `ai review` (Codex) und `code-reviewer` (Claude) |
| Claude-Kontingent ist leer, die Arbeit muss weitergehen | Codex-Worker (`ai -c 1`) |
| soll laufen, auch wenn der Laptop schläft oder aus ist | `ai cloud`, bei Wiederholung `/schedule` |
| in Skripten oder CI | `claude -p "…"` bzw. `codex exec "…"` |

### Kontingent

Die Nutzung zählt zum jeweiligen Abo-Kontingent; parallele Sessions können sich ein Kontingent teilen. Ich setze höchstens zwei Claude-Worker zur Umsetzung ein und nutze Codex für unabhängige Reviews. Wenn verfügbar, wähle ich manuell Haiku für kleine Änderungen, Sonnet für normale Umsetzung und Opus für schwierige Architekturfragen. Die vorhandenen Claude-Subagents und CLI-Standards bleiben verfügbar; es gibt kein automatisches Modellrouting und keine zusätzlichen kostenpflichtigen API-Aufrufe.

## Aufbau des Repos

```
ai-workflow/
├── README.md
├── bin/ai                  Cockpit (tmux)
├── config/
│   ├── CLAUDE.md           Regeln für Claude und Codex
│   ├── settings.json       Claude-Code-Einstellungen
│   ├── tmux.conf
│   ├── worktreeinclude.example
│   └── agents/             eigene Subagents
│       ├── code-reviewer.md
│       ├── researcher.md
│       └── test-writer.md
├── docs/spickzettel.md
├── scripts/check-no-ai-attribution.sh   Wasserzeichen-Prüfung (Hook, Tests, CI)
├── .githooks/commit-msg    lehnt Commits mit KI-Attribution ab
├── .githooks/pre-commit    lehnt Commits mit KI als Autor ab
├── ideas/                  Ideen für nächste Projekte
├── tests/                  unit/, integration/, checks/ (bats)
├── Makefile                make test
└── setup/
    ├── 01-windows.ps1      WSL2, Terminal, Schrift
    └── 02-wsl.sh           Pakete, Claude Code, Codex, Skills, Symlinks
```

## Ideen

- [ideas/office-mode.md](ideas/office-mode.md): Claude-Worker und Codex-Reviewer arbeiten sichtbar zusammen im Pixel-Büro.
- [ideas/sap-mcp-server/](ideas/sap-mcp-server/README.md): ein MCP-Server, der Claude und Codex an ABAP Cloud und RAP anbindet.

Alle meine Repos folgen demselben Doku-Standard: Englisch zuerst, Deutsch als zweite Sprache. Details und ein Prüfskript in [docs/repo-standard.md](docs/repo-standard.md) (Englisch).

## Quellen und Anregungen

Doku: [Claude Code Quickstart](https://code.claude.com/docs/en/quickstart), [Agent View](https://code.claude.com/docs/en/agent-view), [Worktrees](https://code.claude.com/docs/en/worktrees), [Subagents](https://code.claude.com/docs/en/sub-agents), [Agent Teams](https://code.claude.com/docs/en/agent-teams), [Codex CLI](https://github.com/openai/codex).

Aus Blogposts übernommen (Stand Dezember 2026):

- Mehr als drei bis fünf parallele Agenten lohnen sich kaum, weil dann das Review bremst. Zum Einstieg zwei bis drei. ([opencomputer.dev](https://opencomputer.dev/blog/claude-code-parallel-agents-worktrees/), [MindStudio](https://www.mindstudio.ai/blog/claude-code-operator-pattern-parallel-terminals))
- `.worktreeinclude` für `.env` und Co., Abhängigkeiten in jedem Worktree neu installieren. ([opencomputer.dev](https://opencomputer.dev/blog/claude-code-parallel-agents-worktrees/))
- `worktree.baseRef: "head"`, damit Worker auf meinem aktuellen Branch aufbauen statt auf `main`, und `isolation: worktree` für Subagents, die Dateien ändern. ([frr.dev](https://www.frr.dev/posts/claude-code-worktrees-parallel-agents-tips/))
- In der Agent View lassen sich Berechtigungen nur in der Session selbst beantworten, und Sessions überstehen keinen Neustart. ([Herdbell](https://herdbell.com/blog/claude-code-agent-view))
- Für Hintergrundarbeit je nach Zweck Agent View, `-p`, `/loop` oder Routines. ([wmedia.es](https://wmedia.es/en/tips/claude-code-background-agents-map))
- Claude und Codex gegenseitig prüfen lassen. ([DEV Community](https://dev.to/bokuwalily/swarming-claude-code-and-codex-in-parallel-running-multiple-agents-at-once-with-tmux-and-git-1fej))
- Agenten als Figuren in einem Pixel-Büro. ([Pixel Agents](https://github.com/pablodelucca/pixel-agents))
- Attribution abschalten und per Hook absichern. ([wmedia.es](https://wmedia.es/en/tips/claude-code-remove-co-authored-by-claude))
