# swarm

A multi-agent development environment: role-scoped `claude` agents that live in a
Docker container and coordinate through tmux, with per-agent identity (Dex) and a
shared ticket tracker (Plane). Your Mac is a thin client — the agents run in the
container; you attach to drive them.

> Forked from [`tcdent/dotfiles`](https://github.com/tcdent/dotfiles) — Travis built
> this for a bare-metal Debian box; this fork containerizes it (Docker Desktop),
> makes every personal value configurable, and adds a project-aware launcher. See
> [`docs/contributing.md`](docs/contributing.md) for the fork relationship and how to
> send improvements back upstream.

---

## The model in one picture

```
  your Mac (thin client)                 agent-box container
  ┌──────────────────┐   compose exec    ┌────────────────────────────────┐
  │ terminal / tmux  │ ───────────────►  │ tmux  ← the message bus        │
  │ attach           │                   │  ├ acorn2.pm     (claude)       │
  └──────────────────┘                   │  ├ acorn2.lead   (claude)       │   ┌─────┐
                                         │  ├ acorn2.dev1   (claude)  ◄────┼──►│ dex │
   ~/Development  ─ bind mount ─────────►│  ├ acorn2.reviewer (claude)     │   ├─────┤
   ~/.swarm  ─ durable agent state ─────►│  └ acorn2.design (claude)       │   │plane│
                                         └────────────────────────────────┘   └─────┘
```

- **Agents are `claude` panes in one tmux server**, inside `agent-box`. tmux *is* the
  bus: `agent-message` delivers by typing into a target pane.
- **Per-project teams.** Each project gets 5 roles (pm · lead · developer · reviewer ·
  designer), its own identities (`<slug>.<role>@<domain>`), and its own Plane project.
- **Durable.** Identities, Claude state, the project registry, and Dex's DB live on the
  Mac under `~/.swarm`, so they survive container rebuilds and Docker resets.

## Prerequisites

- Docker Desktop (Compose v2), running.
- `secrets/agent.env` (git-ignored) — copy `.env.example` and fill in:
  - `AGENT_DOMAIN` — any identity domain (e.g. `agents.internal`)
  - `CLAUDE_CODE_OAUTH_TOKEN` — run `claude setup-token` on the Mac, paste it
  - `AGENT_CLI_SECRET` — `openssl rand -hex 32`
  - `PLANE_WORKSPACE_SLUG`, `PLANE_ADMIN_PAT` — after Plane is up (below)

## Bring it up

```bash
# core loop + identity
docker compose up -d

# tracker (separate project, shared network)
docker compose -p plane --env-file plane/plane.env \
  -f plane/docker-compose.yml -f plane/docker-compose.agentnet.yml up -d
```

First run only: open `http://localhost:8080`, create your admin account + a workspace
(note its slug → `PLANE_WORKSPACE_SLUG`), and mint an admin PAT → `PLANE_ADMIN_PAT`.

## Drive it

```bash
docker compose exec -it agent-box tmux new -s work     # first time
docker compose exec -it agent-box tmux attach -t work  # thereafter
```

Inside tmux, **`Ctrl-b w`** opens the project picker: resume a project, attach a repo
under `~/Development`, or create a new one. It stands up the 5-agent team and lands you
on the **PM** — your seat. Tell the PM what you want built; it frames sprints and drives
the lead, who routes the developer + reviewer. (You also talk to the **designer** to
shape *what* gets built.) Detach with `Ctrl-b d` — the agents keep running.

→ Full walkthrough: [`docs/operating.md`](docs/operating.md).

## Repo layout

| Path | What |
|------|------|
| `agent-box/` | Dockerfile + entrypoint for the box the agents live in |
| `docker-compose.yaml` | agent-box + dex (Plane is `plane/`, joined on `agentnet`) |
| `dex/`, `plane/` | identity (Dex) + tracker (Plane) service configs |
| `bin/` | the toolchain: `swarm`, `swarm-team`, `swarm-agent`, `agent-message`, `agent-register`, `agent-tracker`, `tinyclaude`, … |
| `agent/` | shared system prompt (`SYSTEM.md`) + agent skills |
| `tinyclaude/profiles/` | the role definitions (pm, lead, developer, reviewer, design) |
| `tmux/`, `nvim/`, `ghostty/`, `claude/`, `rustfmt/` | the underlying dev-env config |

## The dotfiles underneath

This is still a dotfiles repo — the `nvim/`, `tmux/`, `ghostty/`, and `claude/` configs
are mounted into `agent-box` at `~/.config` and used by the agents (and usable on a host
directly: `git clone <repo> ~/.config`, add `~/.config/bin` to `PATH`). `prefix + e`
gives a stats workspace; `nvims`/`nvimw` open files in the running nvim over a socket.

## Docs

- [`docs/operating.md`](docs/operating.md) — driving the team: roles, project lifecycle, tickets, multi-client.
- [`docs/architecture.md`](docs/architecture.md) — how it's wired and *why*: topology, durability, the load-bearing details.
- [`docs/contributing.md`](docs/contributing.md) — the fork relationship + contributing back to upstream.
