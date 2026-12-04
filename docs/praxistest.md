# Praxistest

Die automatischen Tests prüfen das Setup mit Attrappen. Ob Claude und Codex wirklich zusammenarbeiten, zeigt erst ein echter Durchlauf. Dafür gibt es ein kleines Übungsprojekt. Rechne mit 30 bis 45 Minuten, und hak ab, was klappt.

## 1. Installation prüfen

```bash
ai doctor
```

- [ ] Am Ende steht „Alles eingerichtet“.

Wenn nicht, steht unter jedem roten Punkt, was zu tun ist. Danach `ai doctor` noch einmal.

## 2. Übungsprojekt anlegen

```bash
ai playground                 # legt ~/projects/ai-playground an
cd ~/projects/ai-playground
python3 -m unittest           # sollte mit errors=6 scheitern
claude                        # Ordner vertrauen, dann /exit
ai init
ai
```

- [ ] Das Cockpit geht auf: links ORCHESTRATOR, rechts AGENT VIEW, SHELL und CODEX REVIEWER.
- [ ] `Alt+2` zeigt das Fenster mit AGENT 1 und AGENT 2. Beide Claude-Sessions laufen.
- [ ] Im CODEX-REVIEWER-Pane ist Codex angemeldet, also kein Login-Bildschirm.

Falls ein Worker noch „Erst im ORCHESTRATOR dem Ordner vertrauen“ zeigt: im Orchestrator vertrauen und im Worker-Pane Enter drücken.

## 3. Planen und verteilen

Im ORCHESTRATOR, vorher mit `Shift+Tab` in den Plan-Modus:

```text
Lies dir das Projekt an. In der README stehen zwei offene Aufgaben.
Mach einen Plan mit zwei unabhängigen Teilaufgaben, die sich keine Datei teilen.
Schick danach beide als Hintergrund-Agenten los. Jeder Agent macht die Tests seiner
Aufgabe grün, committet und lässt seinen Branch vor dem Fertigmelden mit ai review prüfen.
```

- [ ] Claude legt einen Plan mit genau zwei Teilen vor (word_count und slugify).
- [ ] Nach deinem OK tauchen in der AGENT VIEW zwei neue Zeilen auf.
- [ ] `git worktree list` im SHELL-Pane zeigt zwei neue Worktrees unter `.claude/worktrees/`.

## 4. Zuschauen und eingreifen

- [ ] Ein Agent fragt nach einer Berechtigung (gelb). Mit `→` hineinwechseln, antworten, mit `←` zurück.
- [ ] tmux markiert das Fenster, wenn ein Agent auf dich wartet.
- [ ] Beide Agenten landen am Ende unter „Completed“ oder „Ready for review“.

## 5. Codex prüft

- [ ] Im Bericht jedes Agenten steht ein Codex-Urteil (`MERGEN` oder `NACHARBEIT`).
- [ ] Unter `.git/ai-reviews/` liegt pro Branch eine Datei.

Jetzt der eigentliche Test für Codex. In `textstats/stats.py` steckt ein Fehler, den die vorhandenen Tests nicht abdecken. Verrat ihn nicht. Schreib im CODEX-REVIEWER-Pane nur:

```text
Prüf textstats/stats.py auf Fehler und fehlende Randfälle. Ändere nichts.
```

- [ ] Codex meldet, dass `average_word_length([])` und `longest_word([])` bei einer leeren Liste abstürzen.

Hat Codex das gefunden, funktioniert das zweite Augenpaar. Wenn nicht, ist das auch ein Ergebnis: dann den Review-Prompt in `bin/ai` (Funktion `review_one`) schärfen.

## 6. Zusammenführen

Im ORCHESTRATOR:

```text
Lass code-reviewer beide Agenten-Branches prüfen und gleiche das mit den Codex-Reviews in
.git/ai-reviews/ ab. Wo sind sich beide einig, wo nicht? Was kann ich mergen?
```

- [ ] Die Antwort nennt Übereinstimmungen und Widersprüche zwischen Claude und Codex.
- [ ] Du mergest beide Branches selbst. `python3 -m unittest` ist danach grün.

## 7. Feste Regeln

```bash
git log --format='%h %s%n%b' | grep -iE 'co-authored-by|claude-session|generated with' || echo "sauber"
```

- [ ] Ausgabe: `sauber`. Kein Commit der Agenten trägt ein KI-Wasserzeichen.

Und ein Textstil-Test im ORCHESTRATOR:

```text
Schreib eine kurze Beschreibung für einen Pull Request, der word_count und slugify hinzufügt.
```

- [ ] Kein „Gerne!“, keine Gedankenstrich-Ketten, keine fett gedruckten Etiketten, kein Emoji.
- [ ] `/humanizer` auf einen eigenen, absichtlich geschwollenen Absatz macht ihn spürbar nüchterner.

## 8. Aufräumen

```bash
ai stop
ai clean
```

- [ ] Keine verwaisten Worktrees mehr, außer den Branches, die du behalten willst.

## Rückmeldung

Schick mir die Ausgabe von `ai doctor` und die Punkte, die nicht geklappt haben. Was in der Praxis schiefgeht, wird ein neuer Test, damit es nicht wieder passiert.
