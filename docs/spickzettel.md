# Spickzettel

## Claude Code

| Befehl / Taste | Wirkung |
|---|---|
| `claude` | Neue Session im aktuellen Ordner |
| `claude -c` | Letzte Session fortsetzen |
| `claude -r` | Session aus Liste wählen |
| `claude --worktree <name>` | Session in eigenem git-Worktree (`.claude/worktrees/<name>`) |
| `claude --bg "<auftrag>"` | Hintergrund-Agent starten |
| `claude agents` | Agent View: alle Hintergrund-Agenten |
| `claude attach <id>` / `claude logs <id>` / `claude stop <id>` | Agent übernehmen / Output / stoppen |
| `/bg` oder `←` bei leerer Eingabe | Aktuelle Session in den Hintergrund schicken |
| `/fork` | Kopie der Session als Hintergrund-Agent |
| `/clear` | Neuer Kontext (alte Session per `/resume` erreichbar) |
| `/agents` | Subagents ansehen / anlegen |
| `/model` | Modell wechseln |
| `Shift+Tab` | Berechtigungsmodus wechseln (inkl. Plan-Modus) |
| `Esc` | Laufenden Agenten unterbrechen |

## Cloud (läuft weiter, wenn der Laptop schläft)

| Befehl | Wirkung |
|---|---|
| `claude --cloud "…"` | Claude-Session in der Cloud starten (macht `ai cloud`) |
| `claude -p "…" --cloud <id>` | einer laufenden Cloud-Session eine Nachricht nachschicken |
| `claude --teleport` | Cloud-Session ins Terminal holen |
| `/schedule` | wiederkehrende Aufgabe in der Cloud anlegen, z. B. nächtliches Review |
| `codex cloud exec --env <ID> "…"` | Codex-Aufgabe in der Cloud (macht `ai cloud --codex`) |
| `codex cloud list` | Codex-Cloud-Aufgaben anzeigen |
| `codex apply <TASK_ID>` | Ergebnis einer Codex-Cloud-Aufgabe lokal übernehmen |

## Codex (ChatGPT Pro)

| Befehl | Wirkung |
|---|---|
| `codex` | Interaktive Session im aktuellen Ordner |
| `codex exec "…"` | Ein Auftrag ohne Rückfragen (Skripte, `ai review`) |
| `codex resume` | Frühere Session fortsetzen |
| `/review` | Review: gegen Basis-Branch, uncommittete Änderungen oder Commit (im Pane CODEX REVIEWER) |
| `/permissions` | Festlegen, wann Codex ohne Rückfrage editieren/ausführen darf |
| `/init` | `AGENTS.md` fürs Projekt erzeugen (gilt auch für Claude Code) |

## Agent View

| Taste | Wirkung |
|---|---|
| Tippen + `Enter` | Neuen Hintergrund-Agenten starten |
| `Space` | Reinschauen + antworten |
| `Enter` / `→` | Session voll übernehmen, `←` zurück |
| `Ctrl+T` | Anpinnen |
| `Ctrl+R` | Umbenennen |
| `Ctrl+X` (2×) | Stoppen / löschen |
| `@code-reviewer …` | Agent mit einem bestimmten Subagent starten |
| `?` | Alle Tasten |

## Git-Worktrees

```bash
git worktree list                                # alle Worktrees
git log --oneline main..worktree-agent-1         # was hat Agent 1 gemacht?
git diff main...worktree-agent-1                 # sein Diff
git merge --no-ff worktree-agent-1               # übernehmen (nach Review!)
git worktree remove .claude/worktrees/agent-1    # aufräumen
git diff main...codex-1                          # Diff des Codex-Workers
git worktree remove .worktrees/codex-1           # Codex-Worktree aufräumen
```

## Gute Auftrags-Vorlage

```text
Ziel: <was soll am Ende funktionieren>
Kontext: <relevante Dateien, Entscheidungen, Links>
Grenzen: nur <Dateien/Module> ändern, keine neuen Abhängigkeiten
Fertig, wenn: <Test/Befehl> grün ist und <Kriterium>
Am Ende: kurzer Bericht + Branch-Name
```
