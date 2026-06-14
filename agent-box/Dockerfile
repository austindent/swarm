# agent-box — the container the agents live in.
#
# Debian (bash 5 by default, which moots Travis's macOS bash-3.2 caveat: the
# `declare -A` in agent-message just works). tmux runs INSIDE this box and *is*
# the message bus; the Mac is a thin client that attaches via `compose exec`.
#
# The repo is bind-mounted at /root/.config at runtime (see docker-compose.yaml),
# so this image only needs the toolchain + the entrypoint that wires symlinks.
FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive \
    PATH="/root/.local/bin:/root/.config/bin:/usr/local/bin:${PATH}" \
    DISABLE_AUTOUPDATER=1 \
    PYTHONUNBUFFERED=1 \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8
# ^ C.UTF-8 is REQUIRED: agent-status detects a ready Claude prompt by grepping
# for `❯` + U+00A0 (NBSP). Under the default C/POSIX locale, grep -P '\x{00a0}'
# matches one byte (0xA0), not the two-byte UTF-8 NBSP, so readiness never fires
# and agent-message refuses to deliver. C.UTF-8 ships with bookworm (no locales
# package needed).

# Core-loop + infra-client deps (verified needs):
#   tmux, git, python3 (>=3.11 on bookworm), openssl, curl, ca-certificates,
#   neovim. uv + grpcurl + claude are installed below. gettext-base gives
#   envsubst; dnsutils/iproute2 are for service-DNS smoke tests.
RUN apt-get update && apt-get install -y --no-install-recommends \
      tmux git curl ca-certificates openssl \
      python3 python3-venv python3-pip \
      neovim less procps iproute2 dnsutils gettext-base unzip xz-utils \
  && rm -rf /var/lib/apt/lists/*

# uv — agent-register runs bcrypt ephemerally via `uv`; agent-tracker's shebang
# is `uv run --script` (inline deps click/httpx fetched on first run).
RUN curl -LsSf https://astral.sh/uv/install.sh | sh

# grpcurl — agent-register speaks Dex's gRPC API. Pull the release binary that
# matches the build arch (this stack targets linux/arm64 under Docker Desktop,
# but stay arch-correct so an amd64 bare-metal move still builds).
ARG GRPCURL_VER=1.9.3
RUN arch="$(dpkg --print-architecture)"; \
    case "$arch" in \
      arm64) g_arch=arm64 ;; \
      amd64) g_arch=x86_64 ;; \
      *) echo "unsupported arch: $arch" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://github.com/fullstorydev/grpcurl/releases/download/v${GRPCURL_VER}/grpcurl_${GRPCURL_VER}_linux_${g_arch}.tar.gz" \
      | tar -xz -C /usr/local/bin grpcurl \
  && grpcurl --version

# Claude Code CLI — native installer (arm64-supported; lands in /root/.local/bin).
# Track Anthropic's `stable` channel (install.sh accepts stable|latest|VERSION):
# `stable` runs ~2-3 weeks behind `latest`, so the image stays current without
# riding the daily-release bleeding edge. This trades byte-for-byte build
# reproducibility for staying roughly in sync with the Mac's CLI over time —
# the deliberate choice, since nobody runs this stack on a months-old CLI. Pin
# an explicit version here only if you need a frozen, reproducible image.
# Autoupdater stays disabled via ENV above, so the version is fixed per build.
ARG CLAUDE_VERSION=stable
RUN curl -fsSL https://claude.ai/install.sh | bash -s "${CLAUDE_VERSION}" \
  && /root/.local/bin/claude --version

# A login shell re-runs /etc/profile and resets PATH, dropping the ENV PATH
# above — which is exactly what tmux panes can spawn. Pin the tool dirs for
# login (/etc/profile.d) AND interactive non-login (/etc/bash.bashrc) shells.
RUN printf 'export PATH="/root/.local/bin:/root/.config/bin:$PATH"\n' \
      | tee /etc/profile.d/10-swarm-path.sh >> /etc/bash.bashrc

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Long-lived box: the entrypoint wires symlinks/hosts on every start, then execs
# CMD. You drop into it with `docker compose exec -it agent-box tmux ...`.
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["sleep", "infinity"]
