# Contributing & the upstream relationship

This repo is a fork of [`tcdent/dotfiles`](https://github.com/tcdent/dotfiles). Travis built
the agent system for his own bare-metal Debian box; this fork containerizes it and makes it
configurable. The guiding rule keeps the door open in both directions.

## The "true defaults" rule

**Tracked files carry only generic defaults and placeholders. Every personal or
deployment-specific value lives in git-ignored state** — `secrets/agent.env` and `~/.swarm`.

This is the test for any change: *if a value is specific to one person or one machine, it
does not belong in a committed file.* Swapping Travis's `a10k` for our own values would just
recreate the problem mirror-imaged — the next person to pull would have to un-`<us>` it. So
defaults are neutral (`agents.internal`, `workspace`), and the real values are supplied at
runtime via env. The one exception: where a generic placeholder reads worse than a concrete
example (e.g. an attribution example in `SYSTEM.md`), a real name stays as illustration.

Net effect: this fork can be sent back upstream without anyone renaming anything.

## What changed from upstream

- **Containerization.** New `agent-box/` (Dockerfile + entrypoint), `docker-compose.yaml`,
  `dex/`, `plane/` — the whole Compose-of-siblings topology. agent-mail (an MCP mailbox) was
  dropped from the topology.
- **De-hardcoding.** The hardcoded domain and Dex/Plane endpoints were routed through
  `$AGENT_DOMAIN` and `~/.env`, across `agent-message`, `agent-register`, `agent-tracker`,
  `pane-info`.
- **Community-Plane auth.** `agent-tracker auth init` was adapted from OIDC (a paid Plane
  feature) to Plane's native email/password login, preserving per-agent attribution on the
  free tier.
- **Project launcher.** New `swarm` / `swarm-team` / `swarm-agent` — a project registry +
  team launcher that auto-provisions identities, creates the Plane project, lays out the
  team, self-names the agents, and briefs them with the roster.
- **Durability.** Agent state moved to host bind-mounts under `~/.swarm`.

## Pulling upstream changes

Keep both remotes:

```bash
git remote -v
# origin    your fork
# upstream  https://github.com/tcdent/dotfiles.git
```

The de-hardcode + container work touches the same `bin/` files Travis maintains, so a blind
`merge upstream/main` will conflict there. Prefer **cherry-picking** the specific upstream
improvements you want (`git cherry-pick <sha>`) over wholesale merges — surgical, and no
merge-commit churn.

## Sending changes back

Because nothing personal is committed, a clean improvement here (a bug fix in a `bin/` tool,
a role-prompt refinement) can go upstream as a normal PR against `tcdent/dotfiles`. Keep
container-specific and personal-workflow changes out of such a PR — those are this fork's
concern, not the shared tool's.

## House conventions

- **Don't commit until asked.** Uncommitted work is normal here.
- **Cite `file:line`** when reasoning about existing behavior; flag invented convention as
  assumption rather than fact (see `agent/SYSTEM.md`).
- **Secrets never land in git** — `secrets/`, `plane/plane.env`, and `~/.swarm` are out of
  the tree by design. Verify with `git check-ignore <path>` before committing.
