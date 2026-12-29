# How I work with AI

**English** · [Deutsch](README.de.md)

My setup for building software with AI agents on Windows with WSL2. Dot coordinates the work, Claude Code implements in isolated worktrees, and Codex independently reviews changes before I decide whether to merge.

I'm Maximilian and I mostly work in the SAP world (ABAP, SAP BTP, S/4HANA Cloud, CAP). With this repo I can rebuild the whole setup on a new machine in about 15 minutes.

## How it works

Dot is my primary orchestrator. I describe the goal and constraints to Dot; it plans the work, identifies independent tasks and assigns implementation to Claude Code. Each worker uses a separate git worktree and branch to avoid overwriting another worker or my main checkout. I keep at most two Claude workers active at once.

Codex independently reviews the implementation, tests and exact commit. The builder fixes blockers and tests again, then Codex re-reviews the new commit. Dot summarizes the verified outcome and remaining risks. I read the diff and explicitly decide whether to merge. A draft PR, a successful test or a positive review is not an automatic merge.

```mermaid
flowchart LR
    Me([Maximilian]) -->|goal, context, decisions| D[Dot orchestrator]
    D -->|independent scope| A1[Claude worker 1<br/>own worktree]
    D -->|independent scope| A2[Claude worker 2<br/>own worktree]
    A1 & A2 -->|tested commit| CX[Independent Codex review]
    CX -->|blockers| A1 & A2
    CX -->|review evidence| D
    D --> R{Maximilian reads diff<br/>explicit merge decision}
    R -->|approved| M[(main)]
    R -->|rework| D
```

This is my sole recommended workflow. The `ai` CLI and tmux cockpit are execution tools for its explicit handoffs. They do not automatically route tasks from Dot or enforce model choices. The existing standalone Claude orchestrator remains available only if Dot is unavailable.

### Roles and model selection

| Role | Responsibility |
|---|---|
| Dot | Plan, scope, coordinate explicit handoffs, track blockers and verified results |
| Claude Code (Claude subscription) | Implement and test in isolated worktrees; at most two workers simultaneously |
| Codex (ChatGPT subscription) | Independent read-only review of the diff and tested commit |
| Maximilian | Read the diff and approve or reject the merge |

For implementation, I choose the smallest available Claude model that fits the task: **Haiku** for small, bounded changes, **Sonnet** for routine development, **Opus** for difficult architectural decisions. This is a manual choice using models available in my subscription, not a claim that the CLI automatically selects them. I use the existing subscription-backed clients and do not add paid API calls. The built-in Claude agent configuration and CLI defaults remain unchanged.

The existing CLI review rules support the workflow: the builder can run `ai review`, fix blockers and recheck the exact changed commit until Codex writes `Urteil: MERGEN` or the two-round limit escalates to me. The verdict is a recommendation, not permission to merge. If I explicitly use `ai -c 1` for a Codex implementation worker, I keep the independent review separate from that worker's implementation.

### Shared knowledge and observability

MCP is a shared, scoped knowledge interface for the agents, where configured. I expose only allowed local resources and do not put private documents, credentials, or raw session logs in Git. MCP is not a task router.

[AgentControlCenter](https://github.com/Maxi3010/AgentControlCenter) is a separate local-first observability project. It displays explicit workflow events and opt-in, redacted local telemetry; it does not pretend to inspect unavailable cloud internals or automatically dispatch agents. Hermes is optional and is not connected by default.

## The cockpit

`ai` starts a tmux session with two windows for the current project:

```
Window 1 · lead                                         Window 2 · agents
┌───────────────────────────┬──────────────────┐        ┌──────────────┬──────────────┐
│ ORCHESTRATOR              │ AGENT VIEW       │        │ AGENT 1      │ AGENT 2      │
│ claude                    │ claude agents    │        │ claude       │ claude       │
│                           │ (all background  │        │ agent-1      │ agent-2      │
│ execute Dot's scope       │  agents)         │        │              │              │
│ and track local work      ├────────┬─────────┤        │              │              │
│                           │ SHELL  │ CODEX   │        │              │              │
│                           │ git    │ REVIEWER│        │              │              │
└───────────────────────────┴────────┴─────────┘        └──────────────┴──────────────┘
```

| Pane | Runs | For |
|---|---|---|
| ORCHESTRATOR (legacy pane name) | `claude` | scoped execution and local coordination under Dot |
| AGENT VIEW | `claude agents` | overview of the background agents: working, waiting for me, done |
| SHELL | bash | `git`, tests, `ai review` |
| AGENT 1–N | `claude --worktree agent-N` | Claude workers, each on its own branch |
| CODEX REVIEWER | `codex` | reviews with `/review` against a branch, a commit or uncommitted changes |

The default is two Claude workers, which is also the limit in my Dot-coordinated workflow. The CLI still supports larger configurations (for example `ai -n 3`), but I do not use them in this workflow; and `AI_AGENTS` in `~/.bashrc` or `~/.zshrc` makes it permanent. `ai -c 1` also starts a Codex worker in `.worktrees/codex-1`.

### The pixel office

The agent view is useful but plain. With `ai office` I also see my agents as characters in a pixel-art office in the browser. Whoever is working sits at a desk and types. Whoever is searching reads. Whoever is waiting for me holds up a sign. Finished agents wander around the lounge, and subagents get their own characters.

Under the hood this is [Pixel Agents](https://github.com/pablodelucca/pixel-agents). `ai office` starts it in its own `office` window in the cockpit, with a pinned version and with `--no-terminal`, so the office can only watch and can't start agents itself. I open the link with `?token=…` in the Windows browser, which works directly thanks to mirrored networking.

On first start the office asks in the browser whether it may add hooks to `~/.claude/settings.json`. It changes nothing before that, makes a backup first, and everything stays on `127.0.0.1`. I skipped the optional usage bars, the characters work without them. Everything can be switched off in the office settings.

A trap from my first try: without Node.js in Ubuntu, WSL falls back to the Windows `npx`. The office then runs on Windows, the hooks end up in Claude's Windows settings, and the office never sees the agents in WSL. That's why the setup installs Node.js 22 in Ubuntu, and `ai office` stops if it only finds the Windows `npx`.

Codex doesn't show up in the office yet, Pixel Agents only knows Claude Code so far. How the Codex reviewer could get its own character is in [ideas/office-mode.md](ideas/office-mode.md).

## Setup

You need Windows 10 or 11 (64-bit) with admin rights, a Claude subscription, a ChatGPT subscription and a GitHub account.

### Step 1: Windows

In PowerShell as administrator:

```powershell
mkdir $HOME\Projects -Force; cd $HOME\Projects
git clone https://github.com/Maxi3010/ai-workflow.git
cd ai-workflow
Set-ExecutionPolicy -Scope Process Bypass -Force
.\setup\01-windows.ps1
```

The script installs WSL2 with Ubuntu, Windows Terminal and a coding font. It also writes a `.wslconfig` (8 GB RAM, mirrored networking). Restart the machine afterwards.

### Step 2: Ubuntu

Open Ubuntu from the Start menu, create your user, then:

```bash
git clone https://github.com/Maxi3010/ai-workflow.git ~/projects/ai-workflow
bash ~/projects/ai-workflow/setup/02-wsl.sh
exec $SHELL         # new shell (bash or zsh) so PATH is right
gh auth login      # connect GitHub
claude             # log in once, then /exit
codex              # "Sign in with ChatGPT", then /quit
```

The first `claude` and `codex` open the browser to log in. Under WSL the link can get cut off, and the page then complains about a missing `client_id` parameter. The setup installs `wslu` and sets `BROWSER=wslview` for that reason. If it still fails, copy the full link from the terminal and open it yourself.

The script installs tmux, git, the GitHub CLI, ripgrep, fzf, Node.js 22, Claude Code and Codex. It links the configuration from this repo into `~` instead of copying it, so changes to the setup end up in git automatically.

| File in the repo | Target | Contents |
|---|---|---|
| `config/tmux.conf` | `~/.tmux.conf` | mouse, Alt+arrows, pane titles, status bar |
| `config/settings.json` | `~/.claude/settings.json` (copied, see below) | permissions, agent teams, no AI attribution |
| `config/CLAUDE.md` | `~/.claude/CLAUDE.md` and `~/.codex/AGENTS.md` | rules for both tools: language, roles, git, writing style |
| `config/agents/*.md` | `~/.claude/agents/` | my own subagents |
| `bin/ai` | `~/.local/bin/ai` | the cockpit |

`settings.json` is the exception. Claude Code writes to this file itself, for example the color theme, and rewrites it completely when it does. With a symlink that ended up in the repo and blocked `git pull`. So `scripts/claude-settings.sh apply` copies the rules from the repo into the file and leaves Claude Code's own entries alone. `ai doctor` reports a missing rule, and `scripts/claude-settings.sh apply` puts it back. Every change makes a backup first.

I keep folder names in English: `~/projects` in WSL, `C:\Users\<me>\Projects` on Windows. Repos that agents work on go into `~/projects` in WSL, because the Linux file system there is much faster than `/mnt/c/...`. The Windows projects are reachable through the `~/win-projects` link the setup creates. VS Code opens WSL projects with `code .` straight from Ubuntu.

## A working day

```bash
cd ~/projects/my-repo
ai                 # start the cockpit or reattach
```

The first time in a repo:

```bash
ai init            # creates .worktreeinclude so .env & co. get copied into every worktree
claude             # trust the folder, /exit
ai                 # now the workers can create their worktrees
```

A worktree is a fresh checkout without `node_modules` or venvs. That's why the rules tell agents to install dependencies first and to start dev servers on a free port.

### Plan

I start by describing the goal and constraints to Dot. Implementation workers can use Claude plan mode (`Shift+Tab`) to plan the assigned scope before changing code:

```text
I want a CSV export for the order overview.
Read src/orders/ first, then make a plan that splits into at most 2 independent
tasks (no two tasks touch the same file).
For each task: goal, files, definition of done, how to test it.
```

### Hand out

| Way | When | How |
|---|---|---|
| Subagents | short helper jobs where only the result matters | in the scoped Claude session: "Let the researcher find out how …" |
| Background agents | tasks that can run without me | `ai task "Task 2: …"` or type it into the AGENT VIEW pane. Each one gets a worktree automatically. |
| Worker panes | tasks where I want to have a say | paste the task into AGENT 1 or 2, `Alt+2` switches windows |
| Agent teams (experimental) | agents should coordinate with each other | "Coordinate up to 2 teammates: …". In tmux each one gets its own pane. Uses a lot of tokens. |

A starting prompt for Dot:

```text
Plan the feature as at most 2 independent tasks and explicitly assign them to Claude workers in separate worktrees.
Require tests and independent Codex review (ai review) of each exact commit before reporting done.
```

### Watch

The AGENT VIEW shows who's working, who has a question (yellow) and who's done (green). `Space` peeks in and lets me answer, `Enter` takes over the session, `←` goes back. Permission prompts can only be answered inside the session itself, so switch in with `→`. To get fewer of them, I allow safe commands in `settings.json`. For something nicer to look at there's `ai office`.

Background agents keep running when I close tmux or the terminal. A Windows restart ends them, and I resume them from the agent view afterwards. When an agent waits for me, tmux marks its window in the status bar.

### Review

```mermaid
sequenceDiagram
    participant C as Claude agent
    participant X as Codex (reviewer)
    participant O as Dot
    participant M as Me
    C->>C: implement, test, commit
    C->>X: ai review
    X-->>C: blockers / should / could + verdict
    C->>C: fix blockers (max. 2 rounds)
    C->>O: report incl. Codex verdict
    O->>M: code-reviewer + Codex review summarized
    M->>M: read the diff, merge
```

Dot coordinates explicit review handoffs using the existing CLI rules and commands. I can check any time:

```bash
ai review                    # Codex reviews the current branch
ai review worktree-agent-1   # a specific agent branch
ai review --all              # all agent branches, one after another
```

Every review is saved in `.git/ai-reviews/<branch>.md`. Its first line names the reviewed commit, and a MERGEN only counts for exactly that commit. The exit code says what happened: 0 = MERGEN, 2 = NACHARBEIT (rework), 1 = no valid review (error or timeout after 15 minutes). At the end I ask the orchestrator:

```text
Let code-reviewer check all agent branches and compare that with the Codex reviews in
.git/ai-reviews/. Where do both models agree, where do they disagree?
What can I merge?
```

For quick questions in between I use the CODEX REVIEWER pane with `/review`. Agents commit to their own branches and open draft PRs when needed. Only I merge. Cleaning up: `ai clean`.

## Keep working while the laptop sleeps

Local agents run in WSL on my laptop. When it goes to standby, they freeze. They carry on after wake-up, but nothing happens in between. For work that should keep going while I'm away there are two options.

The first is the cloud. `ai cloud "task"` starts a Claude agent on Anthropic's servers, which works with Pro too. It clones the repo from GitHub, works on its own branch, pushes and opens a draft PR. I can follow it on claude.ai/code or in the Claude app on my phone, and `claude --teleport` brings the session back into the terminal. `ai cloud --codex "task"` does the same at OpenAI. For that I create a cloud environment once on chatgpt.com/codex and put its ID into `~/.bashrc` or `~/.zshrc` as `AI_CODEX_ENV`. I fetch the result with `codex apply <TASK_ID>`.

The cloud only sees what's on GitHub. `ai cloud` warns about uncommitted changes or unpushed commits. Cloud agents use the same quota as local ones.

The second option is keeping the laptop awake. `ai awake` prevents standby while it runs and doesn't change any settings permanently. Closing the lid still puts Windows to sleep. If you want to close the lid on the charger and keep working, set "When I close the lid: Do nothing". The Windows setup asks about it and only changes the setting for plugged-in mode.

Dot coordinates explicit cloud handoffs when I need work to continue while away; `ai cloud` is the execution tool. When I'm back, Codex reviews the branches with `ai review` as usual.

| Situation | What I use |
|---|---|
| laptop stays open and plugged in | local agents, optionally `ai awake` |
| laptop closed on the charger | local agents with the lid setting |
| laptop in the backpack or off | `ai cloud` |
| the same thing every night, e.g. a review | `/schedule` in Claude Code, runs as a scheduled task in the cloud |

## Tests

Anything I'd otherwise have to tell the agents over and over is checked by tests. If anyone breaks an agreement, me, Claude or Codex, a test goes red. On GitHub they run on every push.

```bash
make test               # everything (150+ tests)
make test-unit          # functions of bin/ai and the watermark check, one by one
make test-integration   # real tmux cockpit and setup script in a sandbox
make test-checks        # single checks: rules, config, docs, file formats, lint
```

| Level | What's checked | Examples |
|---|---|---|
| Unit (`tests/unit/`) | each function on its own, without tmux | session names, argument checks, worktrees, `ai review`, watermark detection |
| Integration (`tests/integration/`) | how the parts work together | cockpit layout in tmux, starting the workers, the pixel office, behavior without folder trust, setup with backups, second setup run, skills |
| Single checks (`tests/checks/`) | fixed rules and consistency | no watermarks in the history, latest state, Codex review, English folder names, README matches the code |

`ai doctor` checks whether the real installation is right: programs, logins, links, skills, git settings, Node.js and whether ai-workflow is up to date. I run the whole flow with real agents using `ai playground` and [docs/praxistest.md](docs/praxistest.md) (German).

The tests run in a sandbox with their own `$HOME` and their own tmux server. `claude`, `codex`, `apt-get`, `curl` and `sudo` are stubs that only log their calls. Nothing gets installed and no quota is used.

### Rules that are enforced automatically

| Rule | Enforced by |
|---|---|
| No AI watermarks in commits (`Co-Authored-By: Claude`, `Claude-Session`, "Generated with …") | `attribution` in `settings.json`, rule in `CLAUDE.md`, commit-msg hook in `.githooks/`, test over the whole history |
| Author and committer is me, never an AI identity (otherwise GitHub lists the AI as a contributor) | pre-commit hook in `.githooks/`, author and committer check over the whole history |
| Always work on the latest state | rule in `CLAUDE.md`, `pull.rebase` and `fetch.prune` in the setup, test |
| Codex review required before reporting completion | rule in `CLAUDE.md`, `ai review` is allowed without asking; tests check the configuration, not whether a real review occurred |
| Nothing gets deleted without my permission | `permissions.ask` in `settings.json` for rm, git clean, reset --hard, deleting branches, rebase and similar; rule in `CLAUDE.md`; test that no allow rule undermines it and no agent starts without prompts |
| English folder names (`projects`) | test over docs and scripts |

Since version 2.1.283 Claude Code starts in auto mode and answers most prompts itself. The `ask` rules still apply: deleting and the like always asks me, and `deny` rules block in every mode ([Permission modes](https://code.claude.com/docs/en/permission-modes)). If you want to be asked about every file change, set `"defaultMode": "default"` under `permissions`.

Agents also can't read credentials: `.env`, `~/.ssh`, `~/.aws`, the GitHub token in `~/.config/gh` and the Claude and Codex logins are on `deny`.

The delete rule has a limit: Claude Code checks the command text. If an agent deletes through a detour, say a Python script, the prompt doesn't trigger. That's why the rule is also in `CLAUDE.md`, and agents work in their own worktrees, so your main folder stays untouched.

For watermarks the setting alone isn't enough, some reports say Claude doesn't always follow it. The hook simply rejects such commits. After `setup/02-wsl.sh` it's active, otherwise run `make hooks`.

## Cheat sheet

| Command | Effect |
|---|---|
| `ai` | cockpit in the current repo (2 workers) |
| `ai -n 3` / `ai -c 1` / `ai ~/projects/x` | more Claude workers / plus one Codex worker / other directory |
| `ai task "…"` | send off a Claude background agent |
| `ai cloud "…"` / `ai cloud --codex "…"` | agent in the cloud, keeps going while the laptop sleeps |
| `ai awake` | keep Windows awake while local agents work |
| `ai review [branch]` / `ai review --all` | Codex reviews one or all agent branches, result in `.git/ai-reviews/` |
| `ai list` | agent view in full screen |
| `ai office` | pixel office: agents as characters in the browser |
| `ai init` | prepare a project (`.worktreeinclude`) |
| `ai doctor` | check whether the installation is complete |
| `ai playground` | create the practice project for the hands-on test |
| `ai stop` | close the cockpit, background agents keep running |
| `ai clean` | clean up orphaned worktrees |
| `ai help` | show all commands |

| Key | Effect |
|---|---|
| `Alt+←↑→↓` | switch pane |
| `Alt+1` / `Alt+2` | window lead / agents |
| `Alt+z` | maximize pane and back |
| `Ctrl+b`, then `S` | type into all panes at once |
| `Ctrl+b`, then `d` | leave the cockpit, everything keeps running |
| `Shift+Tab` (in Claude) | switch mode: manual, auto-edit, plan |
| `Esc` (in Claude) | interrupt and redirect the agent |

More in [docs/spickzettel.md](docs/spickzettel.md) (German). For the first real run there's [docs/praxistest.md](docs/praxistest.md) (German).

## What the hands-on test showed

I ran the whole flow in December 2026 with `ai playground`: two Claude agents, one function each, Codex as reviewer.

- Over three rounds Codex found three real Unicode bugs Claude had missed: decomposed umlauts (NFD), combining marks that split words ("İstanbul" turned into "i" and "stanbul"), and Hindi words with vowel signs. A second model as reviewer pays off.
- One agent reported "MERGEN in round two", but the Codex log only had round one. Since then every review names the reviewed commit in its first line, and a MERGEN only counts for exactly that commit.
- `codex exec` hung for 17 minutes because without a terminal it waited for standard input. `ai review` now gives Codex `/dev/null` as input and stops after 15 minutes.
- Merge order matters. Codex runs all tests on each branch. If the other agent's work is missing on a branch, the tests are red and the verdict is NACHARBEIT, even though the branch itself is fine. Fix: merge one branch first, rebase the other onto it and review again.
- The quota is shared. During the test Codex was also busy with work on my website and ended at 8% of the 5-hour window. I'm still measuring what one round costs on its own.
- In my zsh `grep` is an alias for `ripgrep`. For commands I pass on, I use `command grep`.

## What has worked for me

1. One agent, one task, its own files. I split work by files, not by feature names. Two agents in the same module will conflict at merge time at the latest.
2. Every task has a definition of done, for example: done when `npm test` is green and the endpoint returns 200.
3. Plan first, then build. Plan mode saves more time than it costs.
4. Every task ends with tests or a linter. "Should be fine" doesn't count.
5. Whatever Claude builds, Codex reviews before it counts as done.
6. I don't merge anything whose diff I haven't read.
7. I keep at most two Claude workers active in the Dot workflow so reviewing remains manageable.
8. When an agent starts repeating itself, I let it summarize, run `/clear` and restart with the summary. Whatever should stick goes into `CLAUDE.md` or `AGENTS.md`.
9. Commit often. A commit is a checkpoint, and uncommitted work is gone when a worktree gets cleaned up.

### Which tool when

| Situation | Tool |
|---|---|
| quick question or check in the middle of work | subagent (`researcher`, `code-reviewer`) |
| independent task, I don't need to watch | background agent (`ai task`, agent view) |
| task where I want to have a say | worker pane |
| second opinion before merging | `ai review` (Codex) and `code-reviewer` (Claude) |
| Claude quota is empty, work has to go on | Codex worker (`ai -c 1`) |
| should keep running while the laptop sleeps or is off | `ai cloud`, for repeated jobs `/schedule` |
| in scripts or CI | `claude -p "…"` or `codex exec "…"` |

### Quota

Usage counts against the relevant subscription limits; parallel sessions may share a quota. I keep at most two Claude implementation workers and reserve Codex for independent reviews. Where available, I manually select Haiku for small changes, Sonnet for routine implementation and Opus for difficult architecture. The existing configured Claude subagents and CLI defaults remain available; there is no automatic model router or additional paid API usage.

## Repo layout

```
ai-workflow/
├── README.md               English
├── README.de.md            German
├── bin/ai                  cockpit (tmux)
├── config/
│   ├── CLAUDE.md           rules for Claude and Codex (German)
│   ├── settings.json       Claude Code settings
│   ├── tmux.conf
│   ├── worktreeinclude.example
│   └── agents/             my own subagents
│       ├── code-reviewer.md
│       ├── researcher.md
│       └── test-writer.md
├── docs/                   cheat sheet and hands-on test (German)
├── ideas/                  ideas for next projects
├── scripts/check-no-ai-attribution.sh   watermark check (hooks, tests, CI)
├── .githooks/commit-msg    rejects commits with AI attribution
├── .githooks/pre-commit    rejects commits with an AI as author
├── tests/                  unit/, integration/, checks/ (bats)
├── Makefile                make test
└── setup/
    ├── 01-windows.ps1      WSL2, terminal, font
    └── 02-wsl.sh           packages, Node.js, Claude Code, Codex, skills, symlinks
```

## Ideas

- [ideas/office-mode.md](ideas/office-mode.md): Claude workers and the Codex reviewer working together, visibly, in the pixel office.
- [ideas/sap-mcp-server/](ideas/sap-mcp-server/README.md): an MCP server that connects Claude and Codex to ABAP Cloud and RAP.

All my repos follow the same documentation standard: English first, German second. Details and a checker in [docs/repo-standard.md](docs/repo-standard.md).

## Sources and inspiration

Docs: [Claude Code quickstart](https://code.claude.com/docs/en/quickstart), [Agent view](https://code.claude.com/docs/en/agent-view), [Worktrees](https://code.claude.com/docs/en/worktrees), [Subagents](https://code.claude.com/docs/en/sub-agents), [Agent teams](https://code.claude.com/docs/en/agent-teams), [Codex CLI](https://github.com/openai/codex).

Taken from blog posts (as of December 2026):

- More than three to five parallel agents rarely pays off, because reviewing becomes the bottleneck. Start with two or three. ([opencomputer.dev](https://opencomputer.dev/blog/claude-code-parallel-agents-worktrees/), [MindStudio](https://www.mindstudio.ai/blog/claude-code-operator-pattern-parallel-terminals))
- `.worktreeinclude` for `.env` and co., reinstall dependencies in every worktree. ([opencomputer.dev](https://opencomputer.dev/blog/claude-code-parallel-agents-worktrees/))
- `worktree.baseRef: "head"` so workers build on my current branch instead of `main`, and `isolation: worktree` for subagents that change files. ([frr.dev](https://www.frr.dev/posts/claude-code-worktrees-parallel-agents-tips/))
- In the agent view, permissions can only be answered inside the session, and sessions don't survive a restart. ([Herdbell](https://herdbell.com/blog/claude-code-agent-view))
- Depending on the job, use the agent view, `-p`, `/loop` or routines for background work. ([wmedia.es](https://wmedia.es/en/tips/claude-code-background-agents-map))
- Let Claude and Codex check each other. ([DEV Community](https://dev.to/bokuwalily/swarming-claude-code-and-codex-in-parallel-running-multiple-agents-at-once-with-tmux-and-git-1fej))
- Agents as characters in a pixel office. ([Pixel Agents](https://github.com/pablodelucca/pixel-agents))
- Turn off attribution and back it up with a hook. ([wmedia.es](https://wmedia.es/en/tips/claude-code-remove-co-authored-by-claude))
