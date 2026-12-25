ARG NODE_IMAGE=node:26-trixie

FROM ${NODE_IMAGE}

ARG TARGETARCH

ARG PYTHON_VERSION=3.14

ARG OPENCODE_VERSION=2.6.7
ARG OPENCHAMBER_VERSION=2.11.1
ARG PLAYWRIGHT_CLI_VERSION=0.1.24

ARG CLOUDFLARED_VERSION=2026.11.1
ARG TAILSCALE_VERSION=1.104.7

ARG AST_GREP_VERSION=0.40.5
ARG YQ_VERSION=4.47.2

ENV DEBIAN_FRONTEND=noninteractive \
  NPM_CONFIG_UPDATE_NOTIFIER=false \
  NPM_CONFIG_FUND=false \
  PAGER=cat \
  GIT_PAGER=cat

# --------------------------------------------------
# Essential system, development and network tools
# --------------------------------------------------

RUN apt-get update && apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  openssl \
  git \
  git-lfs \
  gh \
  openssh-client \
  jq \
  ripgrep \
  fd-find \
  tree \
  less \
  file \
  lsof \
  strace \
  procps \
  build-essential \
  python3 \
  shellcheck \
  shfmt \
  sqlite3 \
  postgresql-client \
  unzip \
  xz-utils \
  \
  dnsutils \
  iputils-ping \
  netcat-openbsd \
  iproute2 \
  tini \
  pandoc \
  zip \
  ffmpeg \
  poppler-utils \
  && ln -sfn /usr/bin/fdfind /usr/local/bin/fd \
  && git lfs install --system \
  && rm -rf /var/lib/apt/lists/*

# --------------------------------------------------
# yq
# --------------------------------------------------

RUN set -eux; \
  case "${TARGETARCH:-$(dpkg --print-architecture)}" in \
  amd64) arch=amd64 ;; \
  arm64) arch=arm64 ;; \
  *) echo "unsupported architecture" >&2; exit 1 ;; \
  esac; \
  curl -fsSL \
  "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_${arch}" \
  -o /usr/local/bin/yq; \
  chmod 755 /usr/local/bin/yq

# --------------------------------------------------
# Go
# --------------------------------------------------

RUN set -eux; \
  case "${TARGETARCH:-$(dpkg --print-architecture)}" in \
  amd64) goarch=amd64 ;; \
  arm64) goarch=arm64 ;; \
  *) echo "unsupported architecture" >&2; exit 1 ;; \
  esac; \
  goversion="$(curl -fsSL 'https://go.dev/VERSION?m=text' | head -n1)"; \
  curl -fsSL \
  "https://go.dev/dl/${goversion}.linux-${goarch}.tar.gz" \
  | tar -C /usr/local -xz; \
  ln -sfn /usr/local/go/bin/go /usr/local/bin/go; \
  ln -sfn /usr/local/go/bin/gofmt /usr/local/bin/gofmt

# --------------------------------------------------
# uv
# --------------------------------------------------

RUN curl -LsSf https://astral.sh/uv/install.sh \
  | env UV_INSTALL_DIR=/usr/local/bin UV_NO_MODIFY_PATH=1 sh

# --------------------------------------------------
# OpenCode
# --------------------------------------------------

RUN set -eux; \
  case "${TARGETARCH:-$(dpkg --print-architecture)}" in \
  amd64) \
  asset="opencode-linux-x64-baseline.tar.gz" ;; \
  arm64) \
  asset="opencode-linux-arm64.tar.gz" ;; \
  *) echo "unsupported architecture" >&2; exit 1 ;; \
  esac; \
  tmp="$(mktemp -d)"; \
  curl -fsSL \
  "https://opencode.ai/files/bin/${OPENCODE_VERSION}/${asset}" \
  -o "$tmp/opencode.tar.gz"; \
  tar -xzf "$tmp/opencode.tar.gz" -C "$tmp"; \
  install -m 755 "$tmp/opencode" /usr/local/bin/opencode; \
  rm -rf "$tmp"

# --------------------------------------------------
# OpenChamber
# --------------------------------------------------

RUN npm install -g "@openchamber/web@${OPENCHAMBER_VERSION}" \
  && npm cache clean --force

# --------------------------------------------------
# Playwright Agent CLI
# --------------------------------------------------

RUN npm install -g "@playwright/cli@${PLAYWRIGHT_CLI_VERSION}" \
  && npm cache clean --force

# --------------------------------------------------
# ast-grep
# --------------------------------------------------

RUN npm install -g "@ast-grep/cli@${AST_GREP_VERSION}" \
  && npm cache clean --force

# --------------------------------------------------
# User dev
# --------------------------------------------------

RUN useradd -m -u 501 -s /bin/bash dev \
  && mkdir -p \
  /home/dev/.npm-global \
  /home/dev/.config/opencode \
  /home/dev/.config/openchamber \
  /home/dev/.local/share/opencode \
  /home/dev/.local/state/opencode \
  /home/dev/.cache/opencode \
  && chown -R dev:dev /home/dev

# --------------------------------------------------
# Chromium and dependencies
# --------------------------------------------------

# Outside /home/dev, so a volume mounted there does not hide the browsers.
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright

# chown in the same layer, so browser files are not duplicated.
RUN playwright-cli install-browser chromium --with-deps \
  && chown -R dev:dev "${PLAYWRIGHT_BROWSERS_PATH}" \
  && rm -rf /var/lib/apt/lists/*

# --------------------------------------------------
# cloudflared
# --------------------------------------------------

RUN set -eux; \
  case "${TARGETARCH:-$(dpkg --print-architecture)}" in \
  amd64) arch=amd64 ;; \
  arm64) arch=arm64 ;; \
  *) echo "unsupported architecture" >&2; exit 1 ;; \
  esac; \
  curl -fsSL \
  "https://github.com/cloudflare/cloudflared/releases/download/${CLOUDFLARED_VERSION}/cloudflared-linux-${arch}" \
  -o /usr/local/bin/cloudflared; \
  chmod 755 /usr/local/bin/cloudflared; \
  cloudflared --version

# --------------------------------------------------
# Tailscale
# --------------------------------------------------

RUN set -eux; \
  case "${TARGETARCH:-$(dpkg --print-architecture)}" in \
  amd64) arch=amd64 ;; \
  arm64) arch=arm64 ;; \
  *) echo "unsupported architecture" >&2; exit 1 ;; \
  esac; \
  tarball="tailscale_${TAILSCALE_VERSION}_${arch}.tgz"; \
  tmp="$(mktemp -d)"; \
  curl -fsSL \
  "https://pkgs.tailscale.com/stable/${tarball}" \
  -o "$tmp/$tarball"; \
  tar -xzf "$tmp/$tarball" -C "$tmp"; \
  install -m 755 \
  "$tmp/tailscale_${TAILSCALE_VERSION}_${arch}/tailscale" \
  /usr/local/bin/tailscale; \
  install -m 755 \
  "$tmp/tailscale_${TAILSCALE_VERSION}_${arch}/tailscaled" \
  /usr/local/bin/tailscaled; \
  rm -rf "$tmp"; \
  tailscale version

# --------------------------------------------------
# Corporate CA certificates
# --------------------------------------------------

COPY certs/ /usr/local/share/ca-certificates/local/

RUN update-ca-certificates

# --------------------------------------------------
# Global Python (managed by uv)
# --------------------------------------------------

# Outside /home/dev, so a volume mounted there does not hide the interpreter.
ENV UV_PYTHON_INSTALL_DIR=/opt/uv/python \
  UV_PYTHON_BIN_DIR=/opt/uv/bin \
  PATH=/opt/uv/bin:${PATH}

# --default adds `python` and `python3` in addition to `python3.X`.
# Runs after update-ca-certificates to work behind a corporate TLS proxy.
# /etc/profile.d keeps PATH in login shells.
# `pin --global` sets the default version for `uv run` / `uv venv`.
RUN set -eux; \
  UV_NATIVE_TLS=1 uv python install \
  --no-cache \
  --default \
  --preview-features python-install-default \
  "${PYTHON_VERSION}"; \
  chown -R dev:dev /opt/uv; \
  echo 'export PATH="/opt/uv/bin:$PATH"' > /etc/profile.d/uv-python.sh; \
  runuser -u dev -- env HOME=/home/dev \
  uv python pin --global "${PYTHON_VERSION}"; \
  python --version; \
  python3 --version

# --------------------------------------------------
# Data analytics environment
# --------------------------------------------------

# A venv on top of the uv-managed Python. It comes first in PATH,
# so `python` and `pip` use it by default.
ENV PATH=/opt/venv/bin:${PATH}

RUN set -eux; \
  export UV_NATIVE_TLS=1; \
  uv venv --seed --python "${PYTHON_VERSION}" /opt/venv; \
  uv pip install --no-cache --compile-bytecode --python /opt/venv/bin/python \
  ipykernel ddgs \
  numpy pandas matplotlib \
  openpyxl xlrd \
  python-docx pypdf python-pptx odfpy \
  requests beautifulsoup4 lxml; \
  chown -R dev:dev /opt/venv; \
  echo 'export PATH="/opt/venv/bin:$PATH"' >> /etc/profile.d/uv-python.sh; \
  python -c "import ipykernel, numpy, pandas, matplotlib, openpyxl, docx, pypdf, pptx, odf, requests, bs4, lxml"

# --------------------------------------------------
# Playwright skills
# --------------------------------------------------

RUN runuser -u dev -- playwright-cli install --skills=agents -g

# --------------------------------------------------
# DDGS Agent skill
# --------------------------------------------------

RUN install -d -o dev -g dev /home/dev/.agents/skills/ddgs \
  && curl -fsSL \
  https://raw.githubusercontent.com/deedy5/ddgs/main/skills/ddgs/SKILL.md \
  -o /home/dev/.agents/skills/ddgs/SKILL.md \
  && chown -R dev:dev /home/dev/.agents

# --------------------------------------------------
# Playwright configuration
# --------------------------------------------------

COPY --chown=dev:dev playwright-cli.config.json \
  /home/dev/.playwright/cli.config.json

# --------------------------------------------------
# Git configuration
# --------------------------------------------------

RUN git config --system init.defaultBranch main \
  && git config --system fetch.prune true

# --------------------------------------------------
# Runtime environment
# --------------------------------------------------

WORKDIR /home/dev

ENV HOME=/home/dev \
  NPM_CONFIG_PREFIX=/home/dev/.npm-global \
  PATH=/home/dev/.npm-global/bin:/home/dev/go/bin:${PATH}

# CA certificates for all runtimes.
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
  CURL_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt \
  REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt \
  NODE_EXTRA_CA_CERTS=/etc/ssl/certs/ca-certificates.crt \
  UV_NATIVE_TLS=1

COPY opencode.jsonc /etc/opencode/opencode.jsonc
COPY AGENTS.md /etc/opencode/AGENTS.md

EXPOSE 65432

COPY scripts/entrypoint.sh /usr/local/bin/toolbox-entrypoint
RUN chmod +x /usr/local/bin/toolbox-entrypoint
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/toolbox-entrypoint"]

CMD ["openchamber", "--host", "127.0.0.1", "--port", "65432", "--foreground"]

# All runtime processes run as dev.
USER dev