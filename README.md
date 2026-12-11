# Sbx kit for Composio

An sbx **mixin** kit that installs the [Composio Universal CLI][composio] into
an agent sandbox. Once composed onto any workload (Claude Code, Codex, Gemini,
…), the agent gets the `composio` command and can discover and execute 20,000+
tools across 2000+ apps — with Composio's managed auth — from inside an
isolated, egress-controlled microVM.

[composio]: https://github.com/ComposioHQ/composio

## Architecture

```mermaid
flowchart LR
    subgraph sandbox["sbx microVM (egress-controlled)"]
        direction TB
        agent["Workload agent<br/>(Claude Code / Codex / Gemini)"]
        cli["composio CLI<br/>/opt/composio → /usr/local/bin/composio"]
        agent -->|invokes| cli
    end

    subgraph host["Host"]
        proxy["sbx credential proxy<br/>(COMPOSIO_API_KEY)"]
    end

    policy{{"network policy<br/>allow: *.composio.dev"}}

    cli -->|outbound| proxy
    proxy --> policy
    policy -->|api. / backend. / mcp. / app.| composio["Composio platform<br/>(managed auth)"]
    composio -->|brokers calls server-side| apps["2000+ apps<br/>20,000+ tools"]
```

The agent never reaches the target apps directly: the CLI talks only to
`*.composio.dev`, and Composio brokers every downstream app call server-side
with its managed auth.

## What it ships

- The full Composio CLI release bundle at `/opt/composio` (the `composio`
  launcher plus the `.mjs` runtimes and `services/` it loads), with a launcher
  symlink at `/usr/local/bin/composio`.
- A **network policy** allowing runtime egress only to `composio.dev` and its
  subdomains (`api.`, `backend.`, `mcp.`, `app.`). Composio brokers all
  downstream app calls server-side, so the sandbox never needs to reach the
  target apps directly.
- A **credential** request for `COMPOSIO_API_KEY` (optional — the agent can
  also `composio login` interactively).
- **Agent context** telling the agent the CLI is present and how to use it.

The install is baked at build time (we download the official release archive
directly) rather than running the `curl … | bash` installer at create time —
that installer writes into `$HOME/.composio` and edits shell profiles, which an
overlay landing on an unknown base should not do.

## Version

Pinned via the `version` build arg (default `0.6.6`). It drives the download,
the enforced version check (`release-tag.txt` must match), the published
`composio@<version>` provide, and the image tag. Override with
`--build-arg COMPOSIO_VERSION=<x.y.z>` or the kit arg `version`.

## Build, run, verify

```sh
# 1. validate the descriptor (fast, no content build)
docker buildx build . -f composio-cli.yaml --output type=cacheonly

# 2. build an OCI layout for conformance
docker buildx build . -f composio-cli.yaml -t composio-cli:0.6.6 \
  --output type=oci,dest=/tmp/composio-cli-layout,tar=false

# 3. conformance (tag without the version)
kit-tck validate --layout /tmp/composio-cli-layout 0.6.6

# 4. compose onto a workload and run the tool — the check that counts
sbx run <some-workload> --kit . --detached --name t .
sbx exec t composio --version
```

Because the launcher is reached through a symlink, confirm in composition (step
4) that `composio --version` resolves its sidecar runtimes correctly — a
build-stage `test -x` cannot prove that.

## Credential: env vs. proxy-managed

This kit currently injects `COMPOSIO_API_KEY` as a plain environment value
(`proxyManaged: false`) so the CLI reads it directly. To keep the key out of
the container entirely and have sbx's credential proxy inject it into outbound
requests instead, switch to a proxy-managed `inject` rule once Composio's auth
header is confirmed, e.g.:

```yaml
apiKey:
  proxyManaged: true
  inject:
    - domain: backend.composio.dev   # must also be in the network allow list
      header: x-api-key              # confirm the real header/format first
      format: "%s"
```

## Notes / things to confirm before publishing

- **Network allowlist** is deliberately tight to `composio.dev`. If the CLI is
  observed reaching telemetry or other hosts at runtime, widen the `runtime`
  allow list accordingly.
- **Overlay size** is ~125 MB (the CLI bundle embeds a Node runtime). Expected.
- The build stage uses stock `debian:trixie-slim`; it is discarded and only
  needs `apt`, `curl`, and `unzip`.
