# syntax=docker/dockerfile:1

# Build stage: fetch and unpack the Composio CLI release for the target arch.
#
# The release is a TREE, not a lone binary — a ~115 MB `composio` launcher plus
# sidecar .mjs runtimes and a services/ directory it loads at run time — so the
# whole tree ships under /opt/composio and a launcher symlink lands on PATH.
#
# We bake the install at BUILD time rather than running the official
# `curl … | bash` installer at sandbox create: that installer defaults into
# $HOME/.composio (a path that may be a mounted volume on the composed base) and
# rewrites shell profiles — neither of which an overlay should do. We download
# the same release archive it would, directly.
#
# A stock debian base is fine here: this stage is discarded, and the overlay's
# portability depends only on the files it stages, not on where they were built.
# Any base with apt + curl + unzip works.
FROM debian:trixie-slim AS build
ARG COMPOSIO_VERSION
RUN apt-get update && apt-get install -y --no-install-recommends \
      curl ca-certificates unzip \
 && rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    case "$(dpkg --print-architecture)" in \
      amd64) target=linux-x64 ;; \
      arm64) target=linux-aarch64 ;; \
      *) echo "unsupported architecture: $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac; \
    url="https://github.com/ComposioHQ/composio/releases/download/@composio/cli@${COMPOSIO_VERSION}/composio-${target}.zip"; \
    curl -fsSL "$url" -o /tmp/composio.zip; \
    mkdir -p /tmp/unpack; \
    unzip -q /tmp/composio.zip -d /tmp/unpack; \
    mv "/tmp/unpack/composio-${target}" /opt/composio; \
    chmod 0755 /opt/composio/composio; \
    # The pin is a claim about content: make the build enforce it. The release
    # records its own tag in release-tag.txt — fail if it is not what we asked for.
    grep -qx "@composio/cli@${COMPOSIO_VERSION}" /opt/composio/release-tag.txt

# Stage the overlay: the whole CLI tree at /opt/composio, a launcher symlink on
# PATH (/usr/local/bin is already on PATH per the platform floor, so no ENV is
# needed), and normalized ownership. Release archives preserve the publisher's
# uid; the agent needs no write access to the tool's own tree, so flatten to root.
RUN set -eux; \
    mkdir -p /out/opt /out/usr/local/bin; \
    cp -a /opt/composio /out/opt/composio; \
    ln -s /opt/composio/composio /out/usr/local/bin/composio; \
    chown -R 0:0 /out/opt/composio

# The overlay: lands on any workload base. It touches neither /home nor /home/agent.
FROM scratch
COPY --from=build /out /
