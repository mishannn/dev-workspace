# dev-workspace

**A personal Docker-based dev workspace for agentic work.** One sandboxed container with the agent stack, a full developer toolbox and a browser — persisted in a volume, isolated from the host, and reachable through a web UI.

[![Security](https://github.com/mishannn/dev-workspace/actions/workflows/security.yml/badge.svg)](https://github.com/mishannn/dev-workspace/actions/workflows/security.yml)
[![Build image](https://github.com/mishannn/dev-workspace/actions/workflows/build.yml/badge.svg)](https://github.com/mishannn/dev-workspace/actions/workflows/build.yml)

## What's inside

- **Agents out of the box** — [OpenCode](https://opencode.ai) and [OpenChamber](https://github.com/openchamber/openchamber) (web UI) are preinstalled and managed together. Open the UI in a browser and start working.
- **Full toolchain** — Go, Node.js, Python (uv-managed), a data-analytics virtualenv (pandas, numpy, matplotlib, openpyxl, python-docx, pypdf, …), Git + GitHub CLI, sqlite3, psql, ffmpeg, pandoc, poppler-utils.
- **Everyday CLI utilities** — ripgrep, fd, jq, yq, ast-grep, tree, shellcheck, shfmt, strace, lsof, curl, openssh-client and more.
- **Browser automation** — Playwright CLI with Chromium and agent skills preinstalled.
- **Bring your own AI provider** — a small Caddy reverse proxy in front of an OpenAI-compatible gateway keeps the API key out of the agent container.
- **Remote access ready** — `cloudflared` and Tailscale binaries are included for exposing or reaching the workspace.
- **Persistent home** — agent configs, projects, global npm packages and caches live in a named volume, so they survive rebuilds.
- **Per-user initialization** — shell snippets in `init/` are sourced at container start, which makes environment-specific setup (Go proxies, aliases, etc.) easy.

## Architecture

```text
browser ──▶ 127.0.0.1:65432 ──▶ sandbox (OpenCode + OpenChamber)
                                   │  /home/dev        persistent volume
                                   │  /home/dev/init   read-only hooks
                                   ▼
                              http://provider/v1
                                   │
                                   ▼
                           provider (Caddy, adds API key)
                                   │
                                   ▼
                     AI gateway (OpenAI-compatible)
```

| Service | Role |
| --- | --- |
| `sandbox` | The workspace container. Runs the agent stack as non-root user `dev`, with all Linux capabilities dropped, `no-new-privileges` and a dedicated IPv6 egress network. Host services are reachable as `host.docker.internal`. |
| `provider` | A Caddy reverse proxy that injects the gateway API key and streams responses back to the sandbox. |

Published ports (loopback only):

- `127.0.0.1:65432` — OpenChamber UI
- `127.0.0.1:30000-30099` — dev servers and previews started inside the workspace

## Getting started

Requirements: Docker with Compose v2 (BuildKit).

```bash
cp .env.example .env    # fill in the values
docker compose up -d --build
```

Then open <http://127.0.0.1:65432> and sign in with `OPENCHAMBER_UI_PASSWORD`.

The first build takes a while: it installs the system packages, language runtimes, Chromium and the agent tools into the image.

### Environment variables

| Variable | Required | Description |
| --- | --- | --- |
| `PRIVATE_AIGW_BASE_URL` | yes | Base URL of the upstream OpenAI-compatible AI gateway. |
| `PRIVATE_AIGW_KEY` | yes | API key for the gateway. Used only by the `provider` container. |
| `OPENCHAMBER_UI_PASSWORD` | yes | Password for the OpenChamber web UI. Required because the server listens on `0.0.0.0` inside the container. |
| `OPENCHAMBER_PORT` | no | Host port for the UI (default `65432`). |

## Container image and CI

The image is also published to GitHub Container Registry as a multi-arch manifest (`linux/amd64`, `linux/arm64`):

```bash
docker pull ghcr.io/mishannn/dev-workspace:latest
```

| Event | Image tags | Pushed |
| --- | --- | --- |
| Push to `main` | `latest`, `main`, `sha-<commit>` | yes |
| Tag `v*.*.*` | `X.Y.Z`, `X.Y`, `latest` | yes |
| Weekly schedule | same as `main` (refreshes base packages) | yes |
| Pull request | — | no, build-only check |

Each architecture is built natively on its own runner, then combined into a single manifest with SBOM and provenance attestations. GHCR packages are private by default — make the package public in the repository's package settings if you want anonymous pulls.

Security checks run on pushes to `main`, pull requests, and weekly:

- **Hadolint** — Dockerfile linting. Rules that are ignored on purpose (unpinned base packages, etc.) are documented in `.hadolint.yaml`.
- **Trivy** — misconfiguration scan of the Dockerfile and any IaC files added later; fails on medium severity and above.
- **KICS** — security scan of `Dockerfile` and `compose.yaml`; fails on high and critical findings.
- **`docker compose config`** — validates `compose.yaml`.

Dependabot checks for GitHub Actions and base image updates weekly.

## Customizing the workspace

- **Extra CA certificates** — drop `.crt` files into `certs/`. They are added to the system trust store and picked up by every runtime (Python, Node, curl, uv, Go).
- **Startup hooks** — put `*.sh` scripts into `init/`. The entrypoint sources them in alphabetical order before starting OpenChamber (for example, to configure private Go module proxies). The directory is mounted read-only.
- **Projects directory** — create a local `compose.override.yaml` to mount host folders into the workspace. For example:

  ```yaml
  services:
    sandbox:
      volumes:
        - ${HOME}/Projects:/home/dev/Projects
  ```

- **Agent and provider config** — `opencode.jsonc` is baked into the image as the default OpenCode config and points at the `provider` service. Adjust the model discovery endpoint or add providers as needed.
- **Tool versions** — most versions are build args at the top of the `Dockerfile` (`NODE_IMAGE`, `PYTHON_VERSION`, `OPENCODE_VERSION`, `OPENCHAMBER_VERSION`, `PLAYWRIGHT_CLI_VERSION`, `CLOUDFLARED_VERSION`, `TAILSCALE_VERSION`, `AST_GREP_VERSION`, `YQ_VERSION`).
- **More tools** — extend the apt, npm or uv/pip sections of the `Dockerfile`.

## Project layout

```text
.
├── .github/
│   ├── workflows/
│   │   ├── build.yml         # multi-arch build and push to GHCR
│   │   └── security.yml      # Hadolint, Trivy, KICS, compose validation
│   └── dependabot.yml        # weekly GitHub Actions and base image updates
├── .hadolint.yaml            # Hadolint rules and documented ignores
├── Dockerfile                # image: runtimes, CLI tools, agents, Chromium, CA certs
├── compose.yaml              # sandbox + provider services, volumes, networks, ports
├── Caddyfile                 # provider reverse proxy
├── opencode.jsonc            # default OpenCode / provider configuration
├── playwright-cli.config.json
├── scripts/
│   └── entrypoint.sh         # loads init/ hooks, then starts the service
├── init/                     # local startup hooks (gitignored, kept via .gitkeep)
├── certs/                    # local CA certificates (gitignored, kept via .gitkeep)
├── .env.example              # required environment variables
└── .env                      # your local secrets (gitignored)
```

Local-only files (`compose.override.yaml`, `.env`, `init/*`, `certs/*`) are ignored by git.

## Data and persistence

The `agent-home` named volume is mounted at `/home/dev` and holds everything the agents create: configuration, sessions, cloned repositories, global npm packages and caches. Toolchains, the Python environments and the Playwright browsers live under `/opt`, outside the volume, so they are never hidden by the mount.

`docker compose down` keeps the volume; `docker compose down -v` deletes it along with all workspace data, so back it up first if you need it.

## Security model

- The container runs as the unprivileged user `dev` (UID 501) with `cap_drop: ALL`, `no-new-privileges` and `privileged: false`.
- Only loopback ports are published, and the UI requires `OPENCHAMBER_UI_PASSWORD`.
- The upstream API key is held by the `provider` container; the agent container only sees the local proxy URL.
- This is still a development environment with network access and your code mounted into it — treat it like any other dev machine.

## Notes

This is a personal setup shared as a starting point. Some defaults reflect its origin: a private AI gateway behind Caddy, corporate CA certificates and an internal Go proxy example. Swap those for your own provider, certificates and hooks, and you're good to go.
