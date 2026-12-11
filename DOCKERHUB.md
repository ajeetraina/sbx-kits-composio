# Composio kits for Docker Sandboxes

Two standalone [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) kits
(`kind: mixin`) that give any sandbox agent access to
[Composio](https://composio.dev/) — 20,000+ tools across 2000+ apps (GitHub,
Slack, Gmail, Notion, Linear, …) with Composio's managed auth, from inside an
isolated, egress-controlled microVM. Composio brokers every app connection on
its own servers, so the sandbox only ever talks to `composio.dev`.

Source and full docs: https://github.com/ajeetraina/sbx-kits-composio

## Image tags

| Tag | Kit | Exposes Composio as | Credential |
|-----|-----|---------------------|------------|
| `latest`, `cli` | [`composio-cli`](https://github.com/ajeetraina/sbx-kits-composio/tree/main/composio-cli) | the `composio` command on `PATH` | `COMPOSIO_API_KEY` (env; optional — `composio login` also works) |
| `mcp` | [`composio-mcp`](https://github.com/ajeetraina/sbx-kits-composio/tree/main/composio-mcp) | a hosted MCP server registered with Claude Code | `composio` key, proxy-injected as `X-API-Key` (never on disk) |

Use `cli` when you want the agent driving the `composio` command in a shell
(works on any agent). Use `mcp` when you want the tools exposed natively through
Claude Code's MCP client with zero secret on disk.

## Quick start

Store the Composio API key once with sbx (never on the command line); the proxy
injects it from the stored secret, so the key never enters the sandbox:

    echo "$COMPOSIO_API_KEY" | sbx secret set -g composio

Then launch an agent with a kit:

    # CLI on any agent
    sbx run --kit docker.io/ajeetraina777/sbx-kits-composio:cli claude

    # hosted MCP server on Claude Code
    sbx run --kit docker.io/ajeetraina777/sbx-kits-composio:mcp claude

The key is optional at launch: `composio-cli` lets the agent `composio login`
interactively, and `composio-mcp` still registers the server (MCP calls return
unauthorized until a key is set).

## How it works

Each kit contributes the tool (CLI binary or MCP registration), a tight network
policy allowing egress only to `composio.dev`, a credential request, and agent
context so the agent knows the capability exists. The sbx credential proxy holds
the real key and adds it to outbound requests to Composio — `composio-mcp` keeps
the key entirely in the proxy (`X-API-Key` on the wire), while `composio-cli`
defaults to a plain env var and can be switched to proxy injection.

Per-kit build, verify, and credential details live on GitHub:
https://github.com/ajeetraina/sbx-kits-composio
