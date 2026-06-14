# Architecture

How swarm is wired, and the decisions behind it. (For day-to-day driving, see
[`operating.md`](operating.md).)

## Topology — Compose-of-siblings

Two Compose projects share one external bridge network, `agentnet`:

| Service | What it is | Reached in-network as |
|---------|-----------|------------------------|
| `agent-box` | Debian box; tmux + `claude` + the repo `bin/` on PATH. **The agents live here.** | — (attach via `compose exec`) |
| `dex` | Tier-1 identity, `ghcr.io/dexidp/dex` (gRPC 5557 / http 5556) | `dex:5557`, issuer `http://dex:5556/dex` |
| `plane` | Tier-2 tracker, Plane Community self-host | `http://plane-api:8000`, UI `http://localhost:8080` |

`agent-box` + `dex` are in `docker-compose.yaml`; Plane is its own stack
(`plane/docker-compose.yml`) joined to `agentnet` via `plane/docker-compose.agentnet.yml`.
Service-name DNS is the integration spine — nothing is pinned to an IP.

## tmux is the bus

Every agent is a `claude` pane in **one tmux server inside `agent-box`**. `agent-message`
delivers a message by typing it into the target pane (`send-keys`) and submitting — so
the agents are literally on the same bus, and the Mac is just a client attaching to that
in-container server. An agent's identity is its **pane title**, set via Claude's `/rename`
slash-command (Claude owns its title, so anything set externally gets clobbered — `/rename`
is the one thing that sticks).

Agents are **reactive**: a message triggers a turn only when the agent is idle at its
prompt. There's no background mail-poll. `agent-message` gates each send on a readiness
signal (`agent-status:is_input_available` — the `❯` + U+00A0 prompt) and backs off if the
target is mid-turn.

## Durability — `~/.swarm` on the host

The original ran on bare metal, where this state was just files. Containerizing made it
transient; host bind-mounts put the durability back. Everything agent-written lives under
the Mac's `~/.swarm`, mounted into the container:

| Host path | Container | Holds |
|-----------|-----------|-------|
| `~/.swarm/agents` | `/root/.agents` | per-agent `identity.env` + `plane.pat` |
| `~/.swarm/claude` | `/root/.claude` | Claude auth, sessions, onboarding |
| `~/.swarm/projects` | `/root/.swarm/projects` | the project registry (flat JSON) |
| `~/.swarm/dex` | `/data` (dex) | Dex password DB |

Because these are host binds (not Docker volumes), they survive `docker compose down -v`
and Docker Desktop resets. After a **container** restart the running tmux session is gone
(those are in-container processes), but the state persists — `swarm <project>` relaunches a
team with no re-provisioning. Local code lives under `~/Development` (mounted broadly at
`/root/Development`, overridable via `SWARM_PROJECTS_ROOT`) so switching project = `cd`, and
agents can read across repos for shared concepts.

## The project registry

`~/.swarm/projects/<name>.json` maps a project to its dir, slug, Plane project key, and
roster. It's **workstation config** — your Plane project, your agent identities — so it's
deliberately not committed into project repos (one place, host-local, per machine). The
`swarm` CLI is the only writer; flat JSON keeps it inspectable. (A future cross-project
"where did we solve X" knowledge index is the thing that would justify a real DB — kept
separate from this static registry on purpose.)

## Identity & tracker contracts

- **Dex** issues each agent a password identity over gRPC; `agent-register` writes
  `~/.agents/<email>/identity.env`. Identities are `<slug>.<role>@$AGENT_DOMAIN`.
- **Plane** is the durable work-of-record. The project key is the slug uppercased
  (`acorn2` → `ACORN2`). Plane Community has no OIDC (that's a paid tier), so
  `agent-tracker auth init` was adapted to use Plane's native email/password login
  (reusing the Dex-issued identity) + an admin-PAT workspace invite — full per-agent
  attribution on the free tier. Tickets are a *record*, not a queue (see operating).

## Configuration model — nothing personal in the repo

Every deployment-specific value (`AGENT_DOMAIN`, Plane slug/PAT, Claude token, secrets)
is read from `secrets/agent.env` (git-ignored) and `~/.swarm`. The scripts carry only
**generic fallback defaults** (`agents.internal`, `workspace`) so a bare checkout runs but
commits nothing personal. This is what keeps the fork cleanly shareable back upstream.

## Load-bearing details (don't re-discover these)

- **UTF-8 locale is required.** Readiness detection greps for `❯` + U+00A0 (NBSP); under
  the default C/POSIX locale that multibyte char never matches and messaging silently
  refuses. The image sets `LANG=LC_ALL=C.UTF-8`.
- **Claude first-run dialogs** (theme, folder-trust) hang unattended agents. The entrypoint
  seeds `~/.claude.json`; `swarm` pre-trusts each project dir before launch.
- **Pane identity = Claude's session name.** Set it with `/rename`, never
  `tmux select-pane -T` (Claude overwrites that with a task summary).
- **`settings.json` is a copied seed, not a symlink.** Claude mutates user settings at
  runtime; symlinking the repo file would push agent breadcrumbs into version control, so
  the entrypoint copies it to durable `~/.claude` instead.
- **dex runs as root** (`user: "0:0"`) so it can write its DB to the bind-mounted `/data`.
- **Plane login redirects to `localhost:8080`** (unresolvable inside the box), so `auth
  init` uses `follow_redirects=False` — the session cookie is set on the 302 itself.
- **Plane project names reject special characters** — `swarm` sanitizes the display name
  (`acorn-2` → `acorn 2`); the identifier (`ACORN2`) is unaffected.
