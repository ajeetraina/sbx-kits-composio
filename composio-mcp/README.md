# composio-mcp

An sbx **mixin** kit that wires Composio's hosted MCP server
(`https://connect.composio.dev/mcp`) into a **Claude Code** workload. The agent
gets 2000+ apps' worth of tools over a single MCP endpoint — and the Composio
API key is injected on the wire by the sandbox credential proxy, so it never
lands in the agent's environment or in any config file.

This is the "single MCP URL, egress-locked, zero-secret-on-disk" counterpart to
the [`composio-cli`](../composio-cli) mixin. Use `composio-cli` when you want the
agent driving the CLI; use `composio-mcp` when you want tools exposed natively
through the agent's MCP client.

## What it does

It is a **declaration-only mixin** — no image content, no Dockerfile. It
contributes three things to the composed sandbox:

1. **A startup hook** that registers the MCP server with Claude Code using
   Claude's own `claude mcp add-json` (so the config path/format is never
   hard-coded). The stored entry carries **no credential**. If the composed
   workload has no `claude` binary, the hook prints an actionable message and
   does nothing — the kit targets Claude Code.
2. **A credential proxy-inject rule** that adds the `X-API-Key` header to every
   request to `connect.composio.dev`. The real key lives only in the proxy.
3. **A network policy** allowing runtime egress only to `composio.dev` and its
   subdomains (`connect.composio.dev` is listed literally because the inject
   rule requires an exact-match allow entry).

Plus agent context telling the agent the Composio tools are available.

## Build, run, verify

Because it is declaration-only, there is nothing to install — the checks are
all about resolved declarations and composition:

```sh
cd composio-mcp

# 1. validate + build an OCI layout (no layers; annotations + staged sources)
docker buildx build . -f composio-mcp.yaml -t composio-mcp:0.1.0 \
  --output type=oci,dest=/tmp/composio-mcp-layout,tar=false

# 2. conformance
kit-tck validate --layout /tmp/composio-mcp-layout 0.1.0

# 3. inspect resolved declarations without a sandbox
sbx kit inspect ./composio-mcp

# 4. compose onto a Claude Code workload and confirm registration
sbx run <claude-workload> --kit ./composio-mcp --detached --name t .
sbx exec t claude mcp list        # expect a "composio" http server
#   startup-hook output is in /var/log/sbx-kit-startup.log inside the sandbox
```

## Credential: proxy-inject vs. env

This kit uses **proxy injection** (`proxyManaged: true`, inject-only) because the
Composio MCP auth header is known (`X-API-Key`) — the strongest posture, keeping
the key off the agent entirely. If you instead need the key as an environment
variable (e.g. a non-proxy runtime), replace the credential block with an env
form and add the header to the stored MCP JSON using Claude's `${VAR}`
expansion:

```yaml
apiKey:
  name: COMPOSIO_API_KEY
  proxyManaged: false
```
```jsonc
// in the startup hook's JSON:
{"type":"http","url":"https://connect.composio.dev/mcp",
 "headers":{"X-API-Key":"${COMPOSIO_API_KEY}"}}
```

## Notes / things to confirm before publishing

- **Targets Claude Code.** Other agents read MCP config differently; the hook
  degrades rather than failing, but it only registers for `claude`.
- **Confirm proxy TLS injection** against your target sbx runtime — header
  injection requires the egress proxy to rewrite the outbound TLS request to
  `connect.composio.dev`. Verify an authenticated Composio call actually
  succeeds end to end.
- **Endpoint is fixed** at `connect.composio.dev/mcp`. To support a custom /
  per-toolkit Composio MCP URL, promote it to a `version`-style arg and keep the
  inject `domain` and network allow entry in sync with its host.
