#!/usr/bin/env bash
# agent-box entrypoint — runs on every container start.
#
# The repo is bind-mounted at $REPO_DIR (/root/.config), so the wiring that
# points INTO the repo (system prompt, settings, skills) must be (re)created at
# runtime, not baked at build. We also seed the agent-message hosts file (its
# `localhost` self-entry is mandatory — agent-message/agent-register fail fast
# without it) at a path OUTSIDE the mounted repo so the working tree stays clean.
set -euo pipefail

REPO="${REPO_DIR:-/root/.config}"
AGENT_DOMAIN="${AGENT_DOMAIN:-agents.internal}"

mkdir -p /root/.claude/skills /root/.codex

# --- system prompt + settings + skills (single source of truth → both tools) ---
# Mirrors README.md: agent/SYSTEM.md is symlinked into Claude Code AND Codex.
if [[ -e "$REPO/agent/SYSTEM.md" ]]; then
  ln -sfn "$REPO/agent/SYSTEM.md"      /root/.claude/CLAUDE.md
  ln -sfn "$REPO/agent/SYSTEM.md"      /root/.codex/AGENTS.md
fi
# settings.json is SEEDED as a writable copy on durable ~/.claude — NOT symlinked.
# Claude mutates it at runtime (auto-mode acceptance, skip-prompts), and a symlink
# would push those agent breadcrumbs into the tracked repo file. Seed once; the
# live copy then persists on host state. Delete it to re-seed from the repo base.
if [[ -L /root/.claude/settings.json ]]; then rm -f /root/.claude/settings.json; fi
if [[ ! -f /root/.claude/settings.json && -e "$REPO/claude/settings.json" ]]; then
  cp "$REPO/claude/settings.json" /root/.claude/settings.json
fi
for s in agent-message agent-identity agent-tracker get-history-filename restore-history-from-file; do
  [[ -d "$REPO/agent/skills/$s" ]] && ln -sfn "$REPO/agent/skills/$s" "/root/.claude/skills/$s"
done

# --- claude first-run config (so unattended agents don't hang on dialogs) ---
# Seeds theme + onboarding-complete (global) and pre-trusts the agent work dirs.
# Does NOT touch permission/bypass flags — dangerous-action gating stays under
# settings.json control. Idempotent; tolerant of a missing/partial file.
python3 - <<'PY' || true
import json, os
p = os.path.expanduser("~/.claude.json")
try:
    d = json.load(open(p))
except Exception:
    d = {}
d.setdefault("theme", "dark")
d["hasCompletedOnboarding"] = True
proj = d.setdefault("projects", {})
for path in ("/root", "/root/.config"):
    proj.setdefault(path, {})["hasTrustDialogAccepted"] = True
json.dump(d, open(p, "w"), indent=2)
PY

# --- agent-message hosts file (self-entry mandatory) ---
# Both agent-message and agent-register honor $AGENT_MESSAGE_HOSTS; we point it
# outside the mount and create it if absent. Domain comes from $AGENT_DOMAIN.
HOSTS_FILE="${AGENT_MESSAGE_HOSTS:-/root/.agent/agent-message/hosts}"
mkdir -p "$(dirname "$HOSTS_FILE")"
if [[ ! -f "$HOSTS_FILE" ]]; then
  cat > "$HOSTS_FILE" <<EOF
# <user@host[:port] | localhost>   <domain1> [domain2 ...]
# This host's self-entry — column 2 is the identity domain agents derive.
localhost   ${AGENT_DOMAIN}
EOF
fi

# --- auth sanity (non-fatal: warn, don't block the box from starting) ---
if [[ ! -f /root/.claude/.credentials.json && -z "${CLAUDE_CODE_OAUTH_TOKEN:-}" ]]; then
  echo "agent-box: WARNING — no Claude credentials and CLAUDE_CODE_OAUTH_TOKEN unset." >&2
  echo "agent-box:   run \`claude setup-token\` on the Mac and put it in secrets/agent.env." >&2
fi

exec "$@"
