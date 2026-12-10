# Composio Universal CLI

The `composio` CLI is installed and on your `PATH`. Use it to discover and
execute real-world tools — 20,000+ actions across 2000+ apps (GitHub, Slack,
Gmail, Notion, Linear, and more) — directly from the terminal. Composio
brokers the app connections and authentication on its own servers; you call
the CLI, it calls the app.

## Auth

If a `COMPOSIO_API_KEY` is present in the environment the CLI is already
authenticated. Otherwise run `composio login` once to authenticate
interactively.

## Everyday commands

- `composio whoami` — confirm you are authenticated.
- `composio search <query>` — find tools/actions by keyword.
- `composio tools` / `composio apps` — browse available toolkits.
- `composio execute <TOOL_SLUG> --help` — inspect a tool's inputs.
- `composio execute <TOOL_SLUG> '<json-args>'` — run a single action.
- `composio triggers` — set up event listeners (webhooks/polling).

Prefer a focused `composio search` over listing everything — the catalog is
large. When a tool needs an app the user has not connected yet, the CLI will
tell you how to connect it.

## Network

This sandbox can only reach `composio.dev` and its subdomains. That is by
design — all downstream app traffic happens on Composio's servers, not from
here. If a command appears to hang on a network call to some other host, that
host is blocked by policy; surface it rather than retrying.
