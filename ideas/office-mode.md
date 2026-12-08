# Idea: office mode, Claude and Codex at one table

Status: idea, nothing built yet beyond `ai office` (December 2026)

## What it should look like

Right now `ai office` shows the Claude agents as pixel characters. The interesting part of my setup is missing: the Codex reviewer. I want to see a Claude agent finish, walk over to the reviewer's desk, the Codex character reading its branch and then holding up a sign with the verdict. MERGEN in green, NACHARBEIT in red, and the agent walks back to fix things.

That makes the four-eyes principle visible, and it's the kind of thing that looks good as a GIF at the top of a README.

## How it could work

Pixel Agents gets its events from Claude Code hooks. The hook script sends each event as JSON to the local office server (`POST /api/hooks/claude`, bearer token from `~/.pixel-agents/servers/`). The body is the normal Claude hook payload: `hook_event_name`, `session_id`, `tool_name`, `tool_input` and so on.

Codex has no comparable hooks yet. But `ai review` already knows exactly when a review starts, what it reads and how it ends. So `ai review` can report the review itself:

1. On start: a `SessionStart` for a session like `codex-review-<branch>`, so a "Codex" character appears.
2. While Codex runs: `PreToolUse` with a read tool, so the character sits at a desk and reads.
3. At the end: `Stop`, with the verdict as the last message.

Steps for a first version:

- [ ] Check whether the office server accepts events for a session without a transcript file (heuristic mode reads transcripts, hooks mode might not need them).
- [ ] Small `office_event` helper in `bin/ai` that finds running office servers and sends an event. Silent and harmless if no office is running.
- [ ] Call it from `review_one` at start, during the run and at the end.
- [ ] A different character profile for Codex, so it's easy to tell apart.
- [ ] Tests with a fake office server (a few lines of Python that log the requests).
- [ ] Record a GIF of a full round for the README.

Better long term: a proper Codex provider in Pixel Agents itself. The project says adding a tool is "a single subdirectory", and there is already a fork attempt ([pixel-agents-codex](https://github.com/MichaelMa907/pixel-agents-codex)). A pull request upstream would reach far more people than a workaround in my repo.

## Why this could get attention

The pixel offices on their own are already a crowded field. "Two models from two companies review each other, and you can watch it happen" is new. The README needs a GIF at the very top, not a wall of text.
