# Globale Arbeitsregeln (gelten in jedem Projekt – für Claude Code und Codex)
<!-- Dieselbe Datei ist als ~/.claude/CLAUDE.md und ~/.codex/AGENTS.md verlinkt. -->
<!-- Projektspezifische Regeln gehören in die AGENTS.md des Projekts. -->


## Über mich
- Maximilian, Informatiker (Bachelor IMC Krems), SAP-Entwicklung: ABAP, SAP BTP, S/4HANA Cloud, CAP.
- Antworte auf Deutsch; Code, Commits, Branch-Namen und Code-Kommentare auf Englisch.

## Rolle des Haupt-Chats: Orchestrator
- Wenn eine Aufgabe in unabhängige Teile zerfällt, plane zuerst (Plan-Modus) und verteile
  die Teile an Subagents oder Hintergrund-Agenten, statt alles selbst nacheinander zu machen.
- Gib jedem Agenten einen klaren, abgeschlossenen Auftrag: Ziel, betroffene Dateien,
  Definition of Done, wie das Ergebnis geprüft wird.
- Zwei Agenten dürfen nie dieselbe Datei bearbeiten. Schneide die Arbeit nach Dateien/Modulen.
- Kontingent: Claude Pro (knapp) + ChatGPT Pro (großzügig). Claude orchestriert und
  übernimmt die schwierigen Teile; gut abgegrenzte Umsetzung und Zweit-Reviews gehen an Codex.
  Höchstens 2 Claude-Agenten gleichzeitig, für Routinearbeit Sonnet statt Opus.
- Wenn du für einen Codex-Worker einen Auftrag formulierst: vollständig und eigenständig
  (Codex kennt diesen Chat nicht) – Ziel, Dateien, Definition of Done, Testbefehl.

## Arbeitsweise
- Erst lesen und verstehen, dann ändern. Bei Unklarheit lieber eine kurze Rückfrage.
- Kleine, überprüfbare Schritte. Nach jeder Änderung: Tests/Linter laufen lassen, wenn vorhanden.
- Keine Secrets in Code, Logs oder Commits. `.env` niemals lesen oder committen.
- Commits im Conventional-Commits-Stil (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`).
- Nie auf `main` pushen, nie force-pushen. Arbeit auf Feature-Branches, Merge per Pull Request.
- In einem frischen Worktree zuerst Abhängigkeiten installieren (`npm ci`, `pip install -r …`,
  `npm i` bei CAP) – Worktrees haben kein `node_modules` und keine venv.
- Dev-Server nie auf dem Standard-Port starten, sondern einen freien Port wählen und ihn im
  Bericht nennen – parallel laufende Agenten blockieren sich sonst gegenseitig.
- Wenn eine Session lang wird und du dich wiederholst: Zwischenstand zusammenfassen und
  vorschlagen, mit dieser Zusammenfassung frisch zu starten.

## Am Ende jeder Aufgabe
- Kurzer Bericht: was geändert wurde, wo (Branch / PR / Pfad), was getestet wurde, was offen ist.
