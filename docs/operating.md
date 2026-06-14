# Operating the swarm

Driving the team day to day. (For how it's built, see [`architecture.md`](architecture.md).)

## tmux survival kit

Prefix is `Ctrl-b`. You only need a few:

| Keys | Does |
|------|------|
| `Ctrl-b w` | **project picker** — resume / attach / new (the main entry point) |
| `Alt+1` … `Alt+0` | jump straight to pane 1…10 (no prefix) |
| `Alt+\`` | next window (flip between project teams) |
| `Ctrl-b d` | detach — leaves everything running in the container |
| mouse wheel | scroll a pane |

## Starting work on a project

Press **`Ctrl-b w`** (or run `swarm`):

```
  Swarm — pick a project
   1) embers-gis-incident-features  (EMBERSGISINCIDENTFEATURES)  /root/Development/Embers/gis-incident-features
   n) new project
   a) attach an existing directory
   q) quit
  >
```

- a **number** → resume that team.
- **`a`** → attach a repo under `~/Development` you haven't set up yet (incl. nested ones,
  e.g. `Embers/<service>`). Registers it, creates its Plane project, provisions the roster.
- **`n`** → scaffold a new project (dir + `git init`) and stand up its team.

CLI equivalents: `swarm <name>` (resume), `swarm ls`, `swarm rm <name>`. Each project opens
its own window (named for the project) with a row of 5 agents, each launched in the project
dir, auto-named, and pre-briefed with the roster. You land on the **PM**.

## Who you talk to

The roles enforce a hard separation. **You drive through two of them:**

| Role | Pane | You? | What it does |
|------|------|------|--------------|
| **PM** | 1 | **yes — your seat** | frames the epic + sprints *with you*, gates progress, relays the lead's questions in plain language |
| **designer** | 5 | **yes — to shape work** | turns a concept into grounded design docs; the PM works *from* those |
| lead | 2 | no (it surfaces forks to you) | internal coordinator: routes the developer + reviewer, arbitrates evidence |
| developer | 3 | no | implements; reports to the lead |
| reviewer | 4 | no | independently validates; reports to the lead |

So: **tell the PM what you want; talk to the designer to shape it.** The lead/developer/
reviewer run the internal loop — the lead signals 🔴/🟡/🟢 in its summaries so you can see at
a glance when it needs you. A fresh team comes up already knowing its roster (swarm briefs
each agent), so the PM can reach the lead without you introducing them.

## Tickets are a record, not a queue

There's no poller watching Plane — **creating a ticket does not auto-start an agent.** Work
is triggered by *messages* (you → PM → lead → …). What Plane gives you is the durable
work-of-record: as the team executes, the lead files/transitions `<KEY>-<n>` tickets and the
developer/reviewer comment, so Plane reflects reality and survives restarts. To get a
specific ticket worked, point the PM/lead at it in conversation. (Day-to-day the team also
coordinates via per-team sprint docs under `docs/teams/` and the PM's task list.)

View tickets at `http://localhost:8080` → your workspace → the project.

## Multiple projects, multiple clients

- **Several projects:** run `swarm` again per project; each gets its own window. Flip with
  `Alt+\``. (A future `swarm-grid` will stack two teams in a 5×2 view; the pieces are already
  factored for it.)
- **Detach freely** (`Ctrl-b d`) — agents keep running in the container; you don't babysit.
- **Multiple clients at once:** `docker compose exec -it agent-box tmux attach` from several
  terminals — they mirror by default (sized to the smallest). For independent views, attach a
  *grouped* session: `tmux new-session -t work`.
- **From another machine:** point its Docker at the Mac (`docker context create --docker
  host=ssh://you@mac`) and `compose exec` remotely, or SSH in and exec there. The agents never
  move; you're attaching to the same in-container bus from anywhere.

## One-offs without the launcher

You can still drive a single agent by hand: in a pane, `tinyclaude <profile>` then, inside
Claude, `/rename <slug>.<role>@<domain>` to put it on the bus. Useful for a scratch agent;
`swarm` is the path for real project work.

## When something looks stuck

- An agent shows `unavailable` to a sender → it's mid-task or on a dialog; the sender retries.
- A brand-new project dir triggers a one-time "trust this folder?" — pick **1**.
- `agent-message dir global` shows nobody in a pane → that pane never got `/rename`d.
- A message seems ignored → the agent was busy when it arrived; nudge it (it's reactive, not
  a background listener).
