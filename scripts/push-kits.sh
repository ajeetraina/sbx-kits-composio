#!/usr/bin/env bash
# Build and push the Composio mixin kits to a registry as tags of one image.
#
#   ./scripts/push-kits.sh                       # pushes :cli, :latest and :mcp
#   DOCKERHUB_NAMESPACE=me ./scripts/push-kits.sh
#   KIT_IMAGE=sbx-kits-composio ./scripts/push-kits.sh
#   PLATFORMS=linux/amd64 ./scripts/push-kits.sh  # single-arch (default is multi)
#
# These are schema v3 SOURCE kits: the descriptor (composio-<name>.yaml) carries a
# `# syntax=docker/sandbox-kit:3` frontend line, so it IS the build definition and
# is published with `docker buildx ... --push`. `sbx kit push` is NOT used here —
# in current sbx releases it only accepts the v2 packaged `spec.yaml` format and
# rejects a v3 source directory. The buildx frontend validates the descriptor as
# part of the build, so a bad descriptor fails before anything reaches the registry.
set -euo pipefail

namespace="${DOCKERHUB_NAMESPACE:-${DOCKER_NAMESPACE:-ajeetraina777}}"
kit_image="${KIT_IMAGE:-sbx-kits-composio}"
platforms="${PLATFORMS:-linux/amd64,linux/arm64}"
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
image="docker.io/$namespace/$kit_image"

# publish CONTEXT_DIR DESCRIPTOR TAG [TAG...]
# Builds a v3 source kit with docker buildx (one build, many tags) and pushes it.
publish() {
  local context="$1" descriptor="$2"; shift 2
  local tag_args=() tag
  for tag in "$@"; do tag_args+=(-t "$image:$tag"); done
  docker buildx build "$repo_root/$context" -f "$repo_root/$descriptor" \
    --platform "$platforms" "${tag_args[@]}" --push
  for tag in "$@"; do echo "Pushed $image:$tag  (from $descriptor)"; done
}

# composio-cli -> :cli and :latest (the universal, any-agent kit).
# The composio-cli kit lives at the repo root, so its context is "." and its
# descriptor is composio-cli.yaml there.
publish . composio-cli.yaml cli latest

# composio-mcp -> :mcp (Claude Code hosted-MCP kit).
publish composio-mcp composio-mcp/composio-mcp.yaml mcp
