# Repo standard

How my GitHub repos are documented. English first, because most people who find a repo read English. German as a second language, because I'm based in Austria and some readers prefer it.

## The rules

1. `README.md` is in English and is the main version.
2. `README.de.md` is the German version with the same content.
3. Right below the first heading, both have a language switch:
   - `README.md`: `**English** · [Deutsch](README.de.md)`
   - `README.de.md`: `[English](README.md) · **Deutsch**`
4. When one changes, the other changes in the same commit.
5. Code, comments, commit messages and branch names are English.
6. No AI watermarks in commits or PRs, and the author is me (see the main README).

## Check and apply

```bash
scripts/repo-standard.sh check ~/projects/some-repo    # does the repo follow the standard?
scripts/repo-standard.sh switch ~/projects/some-repo   # add the language switch to both READMEs
```

`check` exits with 1 and names what's missing. `switch` only adds the switch line, it doesn't translate.

## Exceptions

- Repos whose README is a course's assignment text, not my own writing. Translating someone else's text doesn't help anyone. Better: write a short README of my own about my solution, in both languages.
- Forks and course templates (GitHub Skills, LinkedIn Learning).
- Repos without content (only an archive or an empty README).
