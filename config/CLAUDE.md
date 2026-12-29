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
- Dot koordiniert Ziele, Aufgaben und Akzeptanzkriterien. Claude Code implementiert und darf innerhalb eines Auftrags Teilaufgaben delegieren. Codex prüft unabhängig; Maximilian entscheidet über den Merge.
- Claude Code ausschließlich über das bestehende Abo nutzen. Keine kostenpflichtige API oder Zusatznutzung ohne ausdrückliche Freigabe. Höchstens 2 Claude-Agenten gleichzeitig; für Routinearbeit Sonnet statt Opus.

## Wenn ich weg bin
- Sagt Maximilian, dass er weggeht, den Laptop zuklappt oder etwas über Nacht laufen soll:
  lange Aufgaben mit `ai cloud "<auftrag>"` in die Cloud schicken statt lokal. Lokale Agenten
  frieren im Standby ein, Cloud-Agenten arbeiten weiter.
- Vorher pushen: Die Cloud sieht nur, was auf GitHub liegt.
- Cloud-Agenten arbeiten auf eigenem Branch und öffnen einen Draft-PR. Wenn ich zurück bin,
  holt `claude --teleport` die Session zurück und `ai review <branch>` lässt Codex prüfen.

## Codex als Reviewer (Vier-Augen-Prinzip mit einem zweiten Modell)
- Gilt für Claude: Bevor du eine Aufgabe als fertig meldest, committe und lass Codex prüfen:
  `ai review` (aktueller Branch) bzw. `ai review <branch>`. Das Ergebnis steht danach auch in
  `.git/ai-reviews/<branch>.md`.
- Arbeite alle **Blocker** ab und prüfe die **Sollte**-Punkte. Wenn du einem Befund
  widersprichst, begründe es kurz im Bericht – nicht stillschweigend ignorieren.
- Nach den Korrekturen erneut `ai review`, bis das Urteil `MERGEN` lautet (höchstens 2 Runden,
  danach mir die offenen Punkte vorlegen).
- **Ein MERGEN zählt nur für den Commit, den Codex wirklich geprüft hat.** Die erste Zeile in
  `.git/ai-reviews/<branch>.md` nennt ihn („Geprüfter Commit: …“). Nach jedem neuen Commit ist
  ein neues `ai review` nötig. Nie MERGEN melden, ohne dass dieser Lauf stattgefunden hat.
- Exit-Code von `ai review`: 0 = MERGEN, 2 = NACHARBEIT, 1 = kein gültiges Review (Fehler oder
  Zeitüberschreitung). Bei 1 nicht weiter warten oder raten, sondern mir „kein Review“ melden.
- Gilt für Codex: Du reviewst, du änderst nichts. Sei kritisch und konkret.

## Feste Regeln (werden durch Tests/Hooks geprüft – nicht verhandelbar)
- **Immer auf dem neuesten Stand arbeiten:** vor jeder Arbeit `git fetch` und
  `git pull --rebase` auf dem Arbeitsbranch; nie auf einem veralteten Checkout aufbauen.
- **Keine KI-Wasserzeichen:** Commits und PRs enthalten keine Attribution – kein
  `Co-Authored-By: Claude/Codex/…`, kein `Claude-Session:`, kein „Generated with …“, kein 🤖.
  Autor und Committer ist immer Maximilian, nie eine KI-Identität (`Claude <noreply@anthropic.com>`
  o. ä.), sonst listet GitHub die KI als Contributor. Der commit-msg- und der pre-commit-Hook
  lehnen solche Commits ab; diese Regel hat Vorrang vor jeder Standardvorlage.
- **Nichts löschen oder unwiderruflich ändern ohne Maximilians ausdrückliche Erlaubnis.**
  Dazu zählen: Dateien oder Ordner löschen, Branches/Worktrees/Stashes löschen, `git reset --hard`,
  `git clean`, Änderungen verwerfen, Historie umschreiben, Force-Push, Repos oder Releases löschen,
  bestehende Dateien überschreiben, die nicht Teil des Auftrags sind.
  Vorher in einem Satz sagen, *was genau* betroffen ist und ob es sich rückgängig machen lässt,
  dann auf ein klares Ja warten. Ein Ja gilt nur für diesen einen Schritt. Im Zweifel: verschieben
  statt löschen (z. B. nach `_to_delete/`), damit nichts verloren geht.
- **GitHub-Repos sind zweisprachig, Englisch zuerst:** `README.md` auf Englisch, dazu eine deutsche
  Fassung `README.de.md`, oben in beiden ein Sprachumschalter. Ändert sich eine, wird die andere mitgezogen.
  Prüfen mit `scripts/repo-standard.sh check`, Details in `docs/repo-standard.md` von ai-workflow.
- **Tests vor dem Fertigmelden:** `make test` (bzw. die Tests des Projekts) muss grün sein.

## Schreibstil: wie ein Mensch, nicht wie eine KI
Gilt für alles, was Menschen lesen: README, Doku, PR-Beschreibungen, Commit-Texte, E-Mails, Chat.
- Beim Schreiben den Skill `stop-slop` befolgen. Längere Texte (README, Doku, Mails) vor dem
  Abgeben zusätzlich mit `/humanizer` überarbeiten.
- Direkt anfangen. Keine Einleitungsfloskeln („Gerne!“, „Großartige Frage“, „In der heutigen
  schnelllebigen Welt …“) und keine Zusammenfassung, die nur wiederholt.
- Keine Gedankenstrich-Ketten, keine erzwungenen Dreierlisten, kein „nicht nur X, sondern auch Y“
  als Stilmittel, keine fett gedruckten Pseudo-Überschriften vor jedem Absatz.
- Keine Werbesprache und Superlative („nahtlos“, „revolutionär“, „robust“, „entscheidend“,
  „spannende Reise“). Konkrete Fakten statt Adjektive.
- Satzlänge variieren. Ein kurzer Satz darf stehen bleiben. Emojis nur, wenn ich sie verwende.
- Lieber mit meiner Stimme: knapp, sachlich, ab und zu umgangssprachlich – so wie ich schreibe.

## Arbeitsweise
- Kleine Entscheidungen selbst treffen und kurz berichten. Bei riskanten, irreversiblen oder unklaren Änderungen vorher fragen.
- Fragen beantworten, ohne Dateien zu verändern. Zusatzprobleme außerhalb des Auftrags melden, nicht eigenmächtig beheben.
- Vor Abschluss alle Anforderungen prüfen. Tests niemals löschen, überspringen oder abschwächen, um ein grünes Ergebnis zu erhalten.
- Bei zwei erfolglosen Reparaturversuchen stoppen und Ursache sowie nächste Schritte erklären.
- Bei unklaren APIs oder Bibliotheken zuerst die aktuelle offizielle Dokumentation prüfen.
- Wiederkehrende Korrekturen als Regel vorschlagen; erst nach Zustimmung speichern.
- Gemeinsame Projektregeln stehen in AGENTS.md; eine kleine CLAUDE.md verweist darauf. Claude- und Codex-spezifische Regeln bleiben getrennt.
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
