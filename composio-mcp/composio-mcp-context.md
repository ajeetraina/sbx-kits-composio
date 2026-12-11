# Composio MCP

A Composio hosted MCP server named **composio** is registered with this
session. It exposes tools across 2000+ apps (GitHub, Slack, Gmail, Notion,
Linear, and more) over a single MCP endpoint — Composio brokers the app
connections and authentication on its own servers.

## Using it

The Composio tools appear under the `composio` MCP server. Discover and call
them the way you would any MCP tool:

- List what's available with `/mcp` (or your client's MCP tool listing).
- Composio exposes meta-tools to search its large catalog — prefer searching
  for the action you need rather than expecting every app's tools to be listed
  up front.
- When a tool needs an app the user has not connected yet, Composio returns a
  connect link; surface it to the user rather than retrying.

## Auth

You do not handle the Composio API key. The sandbox credential proxy injects it
into the `X-API-Key` header of each request to `connect.composio.dev`, so the
key is never present in your environment. If MCP calls come back unauthorized,
no key has been configured for this sandbox — tell the user to set the
`composio` credential.

## Network

This sandbox can reach only `composio.dev` and its subdomains. All downstream
app traffic happens on Composio's servers, not from here, so that is expected.
