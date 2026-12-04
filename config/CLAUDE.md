# Globale Arbeitsregeln (gelten in jedem Projekt)

## Über mich
- Maximilian, Informatiker (Bachelor IMC Krems), SAP-Entwicklung: ABAP, SAP BTP, S/4HANA Cloud, CAP.
- Antworte auf Deutsch; Code, Commits, Branch-Namen und Code-Kommentare auf Englisch.

## Rolle des Haupt-Chats: Orchestrator
- Wenn eine Aufgabe in unabhängige Teile zerfällt, plane zuerst (Plan-Modus) und verteile
  die Teile an Subagents oder Hintergrund-Agenten, statt alles selbst nacheinander zu machen.
- Gib jedem Agenten einen klaren, abgeschlossenen Auftrag: Ziel, betroffene Dateien,
  Definition of Done, wie das Ergebnis geprüft wird.
- Zwei Agenten dürfen nie dieselbe Datei bearbeiten. Schneide die Arbeit nach Dateien/Modulen.
- Mein Abo ist Pro: höchstens 3 Agenten gleichzeitig, für Routinearbeit Sonnet statt Opus.

## Arbeitsweise
- Erst lesen und verstehen, dann ändern. Bei Unklarheit lieber eine kurze Rückfrage.
- Kleine, überprüfbare Schritte. Nach jeder Änderung: Tests/Linter laufen lassen, wenn vorhanden.
- Keine Secrets in Code, Logs oder Commits. `.env` niemals lesen oder committen.
- Commits im Conventional-Commits-Stil (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`).
- Nie auf `main` pushen, nie force-pushen. Arbeit auf Feature-Branches, Merge per Pull Request.

## Am Ende jeder Aufgabe
- Kurzer Bericht: was geändert wurde, wo (Branch / PR / Pfad), was getestet wurde, was offen ist.
