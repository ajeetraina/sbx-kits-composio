# sbx kits for Composio

![Composio sbx kits architecture](docs/architecture.png)

Two standalone [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) kits
(`kind: mixin`) that give any sandbox agent access to [Composio](https://composio.dev/) —
20,000+ tools across 2000+ apps (GitHub, Slack, Gmail, Notion, Linear, …) with
Composio's managed auth, all from inside an isolated, egress-controlled microVM.

Composio brokers every downstream app connection on its own servers, so the
sandbox never needs to reach the target apps directly — it only ever talks to
`*.composio.dev`. The same capability is exposed two ways, so pick the one that
fits your agent:

| Image tag | Kit | Exposes Composio as | Best for |
|-----------|-----|---------------------|----------|
| `cli`, `latest` | [`composio-cli`](./composio-cli.yaml) | the `composio` command on `PATH` | any agent (Claude Code, Codex, Gemini, …) driving the CLI in a shell |
| `mcp` | [`composio-mcp`](./composio-mcp) | a hosted MCP server registered with the agent | Claude Code using Composio tools natively over MCP, **zero secret on disk** |

All three tags are published under one image: `docker.io/ajeetraina777/sbx-kits-composio`.

## What the kits do

**`composio-cli`** installs a tool; **`composio-mcp`** is declaration-only. Each
is a handful of observable, independently verifiable things:

`composio-cli`:
1. Bakes the official Composio CLI release bundle into the overlay at
   `/opt/composio` and symlinks the launcher to `/usr/local/bin/composio`.
2. Declares a `COMPOSIO_API_KEY` credential (optional — the agent can also
   `composio login` interactively). It is injected as a plain env var
   (`proxyManaged: false`), so the CLI reads it directly.
3. Allows network egress only to `composio.dev` and its subdomains
   (`api.`, `backend.`, `mcp.`, `app.`).
4. Injects agent context so the agent knows the `composio` command exists.

`composio-mcp`:
1. Registers Composio's hosted MCP server (`https://connect.composio.dev/mcp`)
   with Claude Code on every boot, using Claude's own CLI.
2. Declares a proxy-managed credential: the key is injected into the `X-API-Key`
   header by the sbx proxy, so it **never** enters the agent env or the stored
   MCP config.
3. Allows egress to `connect.composio.dev` (listed literally so the inject rule
   matches) plus `*.composio.dev`.
4. Injects agent context so the agent knows the Composio MCP tools are available.

## Prerequisites

### 1. Store the Composio API key

Get a key from the [Composio dashboard](https://app.composio.dev/). Store it once
with sbx's secret manager — the key is never baked into a kit, and the sbx proxy
makes it available to the sandbox at runtime (`sbx run` has no `-e` flag):

```console
echo "$COMPOSIO_API_KEY" | sbx secret set composio   # service secrets are global by default
```

Running `sbx secret set composio` with no piped value prompts you for the key
interactively instead. (Older sbx builds used a `-g`/`--global` flag; it is now
deprecated — global is the default, and `--sandbox` scopes a secret to one
sandbox.) Confirm it's stored:

```console
sbx secret ls
```

On the **first** `sbx run` with either kit, sbx asks you to approve sending the
`composio` credential to `*.composio.dev` and records a binding in
`~/.config/sbx/credentials.yaml`. Because the value already lives in the secret
store, you can accept the defaults.

The key is optional at launch: `composio-cli` lets the agent run `composio login`
interactively, and `composio-mcp` still registers the server (MCP calls return
unauthorized until a key is set).

> **Under centralized governance, one org rule is also required.** Each kit
> declares its own egress to `*.composio.dev`, but if `sbx policy ls` shows
> `Governance: Managed by <org>`, that managed policy is default-deny and
> **overrides the kit's allow** — calls fail with a proxy-side 403. The
> governance owner must add a network allow rule for `composio.dev` /
> `connect.composio.dev` to the org policy. Local `sbx policy allow` rules do
> **not** apply to org-managed domains.

### 2. Launch the sandbox with a kit

Layer a mixin onto an agent. From the published images:

```console
# CLI on any agent
sbx run --kit docker.io/ajeetraina777/sbx-kits-composio:cli claude

# hosted MCP server on Claude Code
sbx run --kit docker.io/ajeetraina777/sbx-kits-composio:mcp claude
```

Or from a local clone (the `composio-cli` kit lives at the repo root; `composio-mcp`
is a subdirectory):

```console
git clone https://github.com/ajeetraina/sbx-kits-composio.git
sbx run --kit ./sbx-kits-composio/ claude                 # composio-cli (repo root)
sbx run --kit ./sbx-kits-composio/composio-mcp/ claude    # composio-mcp
```

#### Choosing the agent

The trailing argument (`claude` above) is the **coding agent** that runs inside
the sandbox, a separate axis from the kit. Any supported agent works —
`sbx run --help` lists them:

```
claude, claude-bedrock, codex, copilot, cursor, docker-agent, droid, gemini, kiro, opencode, shell
```

So you can swap `claude` for, say, `codex` (note `composio-mcp` targets Claude
Code specifically — it registers the MCP server via the `claude` CLI and no-ops
with a message on other agents):

```console
sbx run --kit docker.io/ajeetraina777/sbx-kits-composio:cli codex
```

Arguments meant for the agent itself go after a `--` separator, e.g.
`sbx run --kit ...:cli codex -- --help`.

## Confirm the kit installed correctly

Once you're in the sandbox session, use `!` shell escapes to prove the mixin is
really inside.

**`composio-cli` — the command is on `PATH` and runs end-to-end:**

```console
!composio --version          # prints the pinned release (0.6.6)
!composio whoami             # confirms the proxied credential authenticates
!composio search "send an email"
```

The command is `composio` (the kit is *named* `composio-cli`, but it installs a
single `composio` launcher via a symlink — there is no `composio-cli` binary).

**`composio-mcp` — the server is registered with Claude Code:**

```console
!claude mcp list             # expect a "composio" http server at connect.composio.dev/mcp
```

Inside Claude Code the Composio tools then appear natively; the real key never
shows up in the env (`!env | grep -i composio` returns nothing) because the proxy
injects `X-API-Key` on the wire.

## Using Composio from the agent

With `composio-cli`, the agent drives the CLI directly:

```console
composio login                       # or rely on the stored COMPOSIO_API_KEY
composio search "send an email"      # find tools by use case
composio link gmail                  # connect an external account (OAuth via Composio)
composio execute GMAIL_SEND_EMAIL --get-schema
composio execute GMAIL_SEND_EMAIL --params '{ ... }'
```

With `composio-mcp`, the agent just calls the Composio tools through its MCP
client — no shell commands needed. See the
[Composio docs](https://docs.composio.dev) for the full tool catalog.

## Build

These are schema **v3 source kits** (`# syntax=docker/sandbox-kit:3`): the
descriptor *is* the build definition, so they build and push with `docker buildx`
— not `sbx kit push`. The `version` build arg (default `0.6.6`) drives the CLI
download, the enforced `release-tag.txt` check, the published `composio@<version>`
provide, and the image tag.

```console
# validate the descriptor (fast, no content build)
docker buildx build . -f composio-cli.yaml --output type=cacheonly

# build + push all three tags, multi-arch, to Docker Hub
#   (this is exactly what scripts/push-kits.sh and the CI workflow run)
bash ./scripts/push-kits.sh

# or a single kit by hand
docker buildx build . -f composio-cli.yaml \
  --platform linux/amd64,linux/arm64 \
  -t docker.io/ajeetraina777/sbx-kits-composio:cli \
  -t docker.io/ajeetraina777/sbx-kits-composio:latest --push

docker buildx build ./composio-mcp -f ./composio-mcp/composio-mcp.yaml \
  --platform linux/amd64,linux/arm64 \
  -t docker.io/ajeetraina777/sbx-kits-composio:mcp --push
```

Override the pinned version with `--build-arg COMPOSIO_VERSION=<x.y.z>` (or the
kit arg `version`). Pushes to `main` that touch a kit auto-publish via the
**Publish Kits** GitHub Actions workflow (`.github/workflows/push-kits.yaml`),
which needs the `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` repo secrets.

## Troubleshooting

If `sbx run --kit docker.io/...` fails with a **mount-policy error**
(`mount policy denied: /Users/<you>`), the runtime is refusing to mount your home
directory. `sbx run` mounts the current working directory into the sandbox, and
mounting your whole home dir is blocked for safety — run from any directory other
than your home directory.

If a call fails with a proxy-side **403** (`Blocked by network policy … no
matching allow rule`), your sandbox is under centralized governance and the
managed policy lacks a `composio.dev` allow rule — see the governance note above;
the kit's own allow list cannot widen egress under managed governance.

If `composio` commands return **401/unauthorized**, the credential isn't reaching
Composio: confirm `sbx secret ls` shows `composio` and that you approved the
credential binding on first run.
